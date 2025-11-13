import Foundation
import Supabase

protocol VisionFeedServiceProtocol {
    func fetchFriendsVisionFeed(limit: Int, offset: Int) async throws -> [VisionFeedEntry]
    func viewerHasActiveVisions() async -> Bool
}

/// Aggregates feed by (user, vision, day).
/// Server-first via RPC `friends_vision_feed`; falls back to client aggregation.
final class VisionFeedService: VisionFeedServiceProtocol {
    private let client: SupabaseClient
    private let getCurrentUser: () -> UUID?

    init(client: SupabaseClient, getCurrentUser: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUser = getCurrentUser
    }

    // MARK: Public API
    func fetchFriendsVisionFeed(limit: Int, offset: Int) async throws -> [VisionFeedEntry] {
        // Try RPC first
        if let entries = try? await fetchViaRPC(limit: limit, offset: offset) { return entries }
        return try await fetchViaClientAggregation(limit: limit, offset: offset)
    }

    func viewerHasActiveVisions() async -> Bool {
        guard let viewerId = getCurrentUser() else {
#if DEBUG
            print("❌ [VisionFeedService] viewerHasActiveVisions requires auth")
#endif
            return false
        }
        do {
            let response = try await client
                .from("habits")
                .select("id", head: true, count: .exact)
                .eq("user_id", value: viewerId.uuidString.lowercased())
                .limit(1)
                .execute()
            return (response.count ?? 0) > 0
        } catch {
#if DEBUG
            print("❌ [VisionFeedService] viewerHasActiveVisions failed: \(error.localizedDescription)")
#endif
            return false
        }
    }

    // MARK: RPC path
    private func fetchViaRPC(limit: Int, offset: Int) async throws -> [VisionFeedEntry] {
        guard let viewerId = getCurrentUser() else { throw ServiceError.notAuthenticated }
        struct FriendsFeedParams: Encodable { let viewer_uuid: String; let limit_in: Int; let offset_in: Int }
        let res = try await client
            .rpc("friends_vision_feed", params: FriendsFeedParams(viewer_uuid: viewerId.uuidString, limit_in: limit, offset_in: offset))
            .execute()

        // Expecting backend to shape UI-friendly rows. If not, fall back.
        struct RPCRow: Decodable {
            let user_id: String
            let username: String
            let displayName: String
            let avatar_url: String?
            let vision_id: String
            let vision_name: String
            let vision_emoji: String?
            let date_key: String
            let last_event_at: Date
            let like_count: Int
            let is_liked: Bool
            let panels: [PanelRow]
            struct PanelRow: Decodable { let id: String; let habit_id: String; let habit_name: String; let back_url: String; let front_url: String?; let created_at: Date; let post_id: String? }
            let has_incomplete: Bool
        }

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .iso8601
        let rows = try decoder.decode([RPCRow].self, from: res.data)
        let entries = rows.map { r in
            // derive latest post id from panel rows if provided; fallback to parsing id as UUID
            let latestPanel = r.panels.max(by: { $0.created_at < $1.created_at })
            let latestUUID: UUID? = {
                if let pid = latestPanel?.post_id, let u = UUID(uuidString: pid) { return u }
                if let idStr = latestPanel?.id, let u = UUID(uuidString: idStr) { return u }
                return nil
            }()
            return VisionFeedEntry(
                id: "\(r.user_id)-\(r.vision_id)-\(r.date_key)",
                user: .init(id: UUID(uuidString: r.user_id)!, username: r.username, displayName: r.displayName, avatarURL: r.avatar_url),
                vision: .init(id: UUID(uuidString: r.vision_id)!, name: r.vision_name, emoji: r.vision_emoji),
                dateKey: r.date_key,
                panels: r.panels.map { p in
                    HabitPanel(
                        id: p.id,
                        habitId: UUID(uuidString: p.habit_id)!,
                        habitName: p.habit_name,
                        backURL: p.back_url,
                        frontURL: p.front_url,
                        createdAt: p.created_at
                    )
                },
                hasIncomplete: r.has_incomplete,
                lastEventAt: r.last_event_at,
                isLiked: r.is_liked,
                likeCount: r.like_count,
                latestPostId: latestUUID
            )
        }
        await cacheAvatars(entries)
        return entries
    }

    // MARK: Client aggregation fallback
    private func fetchViaClientAggregation(limit: Int, offset: Int) async throws -> [VisionFeedEntry] {
        guard let viewerId = getCurrentUser() else { throw ServiceError.notAuthenticated }

        // 1) Fetch friends list including self
        let friendsRes = try await client
            .from("friends_view") // expected view of accepted friendships
            .select("friend_id")
            .eq("user_id", value: viewerId.uuidString)
            .execute()
        let friendsArr = (try? JSONSerialization.jsonObject(with: friendsRes.data) as? [[String: Any]]) ?? []
        var userIds = Set<String>(friendsArr.compactMap { $0["friend_id"] as? String })
        userIds.insert(viewerId.uuidString)

        // 2) Active visions today for those users
        let todayStart = Calendar.current.startOfDay(for: Date())
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: todayStart)!
        let userIdList = Array(userIds)
        guard !userIdList.isEmpty else { return [] }

        let visionsRes = try await client
            .from("habits")
            .select("id,user_id,title,emoji")
            .in("user_id", values: userIdList)
            .execute()
        let visions = try JSONDecoder.tv().decode([VisionRow].self, from: visionsRes.data)

        // 3) Most recent posts today per user+vision
        let postsRes = try await client
            .from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,caption,created_at")
            .gte("created_at", value: ISO8601DateFormatter().string(from: todayStart))
            .lt("created_at", value: ISO8601DateFormatter().string(from: tomorrow))
            .in("user_id", values: userIdList)
            .order("created_at", ascending: false)
            .execute()
        let posts = try JSONDecoder.tv().decode([SupabaseManager.PostModel].self, from: postsRes.data)

        // 4) Profiles for header
        let profileIds = userIdList
        let profilesRes = try await client
            .from("user_profiles")
            .select("id,username,displayName,profile_image_url")
            .in("id", values: profileIds)
            .execute()
        let profiles = try JSONDecoder.tv().decode([ProfileRow].self, from: profilesRes.data)
        let idToProfile = Dictionary(uniqueKeysWithValues: profiles.map { ($0.id.lowercased(), $0) })

        // Aggregate panels by (user, vision, day)
        struct Key: Hashable { let userId: String; let visionId: String; let dateKey: String }
        var groups: [Key: [SupabaseManager.PostModel]] = [:]
        for p in posts {
            guard let createdAt = p.created_at else { continue }
            let dk = VisionFeedMapping.dateKey(from: createdAt)
            let k = Key(userId: p.user_id.uuidString.lowercased(), visionId: p.vision_id.uuidString.lowercased(), dateKey: dk)
            groups[k, default: []].append(p)
        }

        // Build entries
        var entries: [VisionFeedEntry] = []
        for (k, ps) in groups {
            guard let profile = idToProfile[k.userId],
                  let vision = visions.first(where: { $0.id.uuidString.lowercased() == k.visionId }) else { continue }
            let lastAt = ps.compactMap { $0.created_at }.max() ?? Date()

            // Panels: keep most recent per habit is not determinable here (no habit id in posts).
            // We use post id as panel id and caption as habit name fallback; callers may enrich later.
            let panels: [HabitPanel] = ps.compactMap { p in
                guard let pid = p.id, let createdAt = p.created_at else { return nil }
                return HabitPanel(
                    id: pid.uuidString,
                    habitId: p.vision_id, // best available proxy if habits map 1:1 with visions
                    habitName: vision.title ?? vision.action ?? "",
                    backURL: p.image_url_back,
                    frontURL: p.image_url_front,
                    createdAt: createdAt
                )
            }

            // Most recent post in this group
            let latest = ps.sorted { ($0.created_at ?? .distantPast) > ($1.created_at ?? .distantPast) }.first

            let entry = VisionFeedEntry(
                id: "\(k.userId)-\(k.visionId)-\(k.dateKey)",
                user: .init(
                    id: UUID(uuidString: profile.id)!,
                    username: profile.username,
                    displayName: profile.displayName,
                    avatarURL: profile.profile_image_url
                ),
                vision: .init(
                    id: UUID(uuidString: k.visionId)!,
                    name: vision.title ?? vision.action ?? "",
                    emoji: vision.emoji
                ),
                dateKey: k.dateKey,
                panels: panels,
                hasIncomplete: true, // can refine via RPC/another query
                lastEventAt: lastAt,
                isLiked: false,
                likeCount: 0,
                latestPostId: latest?.id
            )
            entries.append(entry)
        }

        // Sort and page
        entries.sort { $0.lastEventAt > $1.lastEventAt }
        let start = min(offset, entries.count)
        let end = min(start + limit, entries.count)
        let page = Array(entries[start..<end])
        await cacheAvatars(page)
        return page
    }

    // MARK: Local DTOs
    private struct ProfileRow: Decodable { let id: String; let username: String; let displayName: String; let profile_image_url: String? }
    private struct VisionRow: Decodable {
        let id: UUID
        let user_id: UUID
        let title: String?
        let action: String?
        let emoji: String?
    }
}

private extension VisionFeedService {
    func cacheAvatars(_ entries: [VisionFeedEntry]) async {
        await MainActor.run {
            entries.forEach { entry in
                AvatarStore.shared.upsert(
                    userId: entry.user.id.uuidString,
                    url: entry.user.avatarURL,
                    username: entry.user.username,
                    displayName: entry.user.displayName
                )
            }
        }
    }
}


