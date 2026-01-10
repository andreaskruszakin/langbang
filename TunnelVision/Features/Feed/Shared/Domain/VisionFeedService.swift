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
    private let habitRepository: HabitRepositoryProtocol
    private let socialRepository: SocialRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let visionRepository: VisionRepositoryProtocol
    private let getCurrentUser: () -> UUID?
    private let captureService: VisionCaptureService

    init(
        client: SupabaseClient,
        habitRepository: HabitRepositoryProtocol,
        visionRepository: VisionRepositoryProtocol,
        profileRepository: ProfileRepositoryProtocol,
        socialRepository: SocialRepositoryProtocol,
        getCurrentUser: @escaping () -> UUID?
    ) {
        self.client = client
        self.habitRepository = habitRepository
        self.visionRepository = visionRepository
        self.profileRepository = profileRepository
        self.socialRepository = socialRepository
        self.getCurrentUser = getCurrentUser
        self.captureService = VisionCaptureService(visionRepository: visionRepository, getCurrentUser: getCurrentUser)
    }

    // MARK: Public API
    func fetchFriendsVisionFeed(limit: Int, offset: Int) async throws -> [VisionFeedEntry] {
        guard let viewerId = getCurrentUser() else { throw ServiceError.notAuthenticated }
        let userIds = try await fetchFeedUserIds(including: viewerId)
        guard !userIds.isEmpty else { return [] }
        return try await buildVisionFeedEntries(userIds: userIds, viewerId: viewerId, limit: limit, offset: offset)
    }

    func viewerHasActiveVisions() async -> Bool {
        guard let viewerId = getCurrentUser() else {
#if DEBUG
            print("❌ [VisionFeedService] viewerHasActiveVisions requires auth")
#endif
            return false
        }
        do {
            let count = try await self.habitRepository.countHabits(userId: viewerId)
            return count > 0
        } catch {
#if DEBUG
            print("❌ [VisionFeedService] viewerHasActiveVisions failed: \(error.localizedDescription)")
#endif
            return false
        }
    }

    // MARK: - Feed assembly helpers
    private func fetchFeedUserIds(including viewerId: UUID) async throws -> [UUID] {
        var ids: Set<UUID> = [viewerId]
        
        do {
            let rows = try await self.socialRepository.fetchAcceptedFriends(userId: viewerId)
            rows.forEach { row in
                if let addressee = row.addressee_id { ids.insert(addressee) }
                if let requester = row.requester_id { ids.insert(requester) }
            }
        } catch {
#if DEBUG
            print("❌ [VisionFeedService] fetchFeedUserIds failed: \(error.localizedDescription)")
#endif
        }

        return Array(ids)
    }

    private func buildVisionFeedEntries(userIds: [UUID], viewerId: UUID, limit: Int, offset: Int) async throws -> [VisionFeedEntry] {
        let calendar = Date.tv_calendar
        let todayStart = calendar.startOfDay(for: Date())
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: todayStart) else { return [] }
        let dayKey = todayStart.tv_dayKey()

        async let profilesTask = self.profileRepository.fetchUserProfiles(ids: userIds)
        async let postsTask = self.socialRepository.fetchPosts(visionId: nil, userId: nil, userIds: userIds, startAt: todayStart, endAt: tomorrow, limit: 1000, offset: 0)
        async let statusesTask = self.habitRepository.fetchHabitStatuses(userIds: userIds, dayKey: dayKey)
        async let boostsTask = self.socialRepository.fetchBoostsByUsers(userIds: userIds, dayKey: dayKey)
        
        let habits = try await self.habitRepository.fetchHabitsByUser(userIds: userIds)
        let visionGroups = try await self.visionRepository.fetchVisionGroupsByHabits(habits: habits)
        
        let profiles = try await profilesTask
        let rawPosts = try await postsTask
        let statuses = (try? await statusesTask) ?? []
        let boosts = (try? await boostsTask) ?? []
        
        let postsModels = rawPosts.map { row in
            SupabaseManager.PostModel(
                id: row.id,
                user_id: row.user_id,
                vision_id: row.vision_id,
                image_url_back: row.image_url_back,
                image_url_front: row.image_url_front,
                created_at: row.created_at,
                vision_capture_id: row.vision_capture_id
            )
        }
        
        let posts = await backfillCapturesIfNeeded(
            posts: postsModels,
            habits: habits,
            viewerId: viewerId
        )
        
        let likesInfo = try await fetchLikesInfo(posts: posts, viewerId: viewerId)

        let entryVisionGroups = Dictionary(uniqueKeysWithValues: visionGroups.map { ($0.id, $0) })
        
        let entries = assembleEntries(
            habits: habits,
            visionGroups: entryVisionGroups,
            profiles: profiles,
            posts: posts,
            statuses: statuses,
            boosts: boosts,
            viewerId: viewerId,
            likesInfo: likesInfo,
            defaultDayKey: dayKey
        )

        let sorted = entries.sorted { $0.lastEventAt > $1.lastEventAt }
        let start = min(offset, sorted.count)
        let end = min(start + limit, sorted.count)
        guard start < end else {
            await cacheAvatars([])
            return []
        }
        let page = Array(sorted[start..<end])
        await cacheAvatars(page)
        return page
    }

    private func assembleEntries(
        habits: [HabitHeaderRow],
        visionGroups: [UUID: VisionGroupMetaRow],
        profiles: [UserProfileRow],
        posts: [SupabaseManager.PostModel],
        statuses: [HabitStatusRow],
        boosts: [BoostFullRow],
        viewerId: UUID,
        likesInfo: LikesInfo,
        defaultDayKey: String
    ) -> [VisionFeedEntry] {
        let habitMap = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, $0) })
        var descriptorByKey: [VisionGroupKey: VisionDescriptor] = [:]
        var habitNames: [UUID: String] = [:]

        for habit in habits {
            let groupId = habit.vision_group_id ?? habit.id
            let key = VisionGroupKey(userId: habit.user_id, groupId: groupId)
            var descriptor = descriptorByKey[key] ?? VisionDescriptor(groupId: groupId, userId: habit.user_id, name: "", emoji: nil, defaultHabitId: habit.id)
            if descriptor.name.isEmpty {
                descriptor.name = habit.title?.isEmpty == false ? habit.title! : "Habit"
            }
            if descriptor.emoji == nil {
                descriptor.emoji = habit.emoji
            }
            descriptor.defaultHabitId = descriptor.defaultHabitId ?? habit.id
            descriptorByKey[key] = descriptor
            habitNames[habit.id] = habit.title ?? "Habit"
        }

        for group in visionGroups.values {
            let key = VisionGroupKey(userId: group.id, groupId: group.id) // TODO: Rechecked was changed from user_id
            if var descriptor = descriptorByKey[key] {
                descriptor.name = group.name ?? ""
                descriptor.emoji = group.emoji ?? descriptor.emoji
                descriptorByKey[key] = descriptor
            } else {
                descriptorByKey[key] = VisionDescriptor(groupId: group.id, userId: group.id, name: group.name ?? "", emoji: group.emoji, defaultHabitId: nil)
            }
        }

        var builders: [VisionGroupKey: EntryBuilder] = [:]
        for post in posts {
            guard let habit = habitMap[post.vision_id] else { continue }
            let groupId = habit.vision_group_id ?? habit.id
            let key = VisionGroupKey(userId: post.user_id, groupId: groupId)
            let descriptor = descriptorByKey[key] ?? VisionDescriptor(groupId: groupId, userId: post.user_id, name: habit.title ?? "Habit", emoji: habit.emoji, defaultHabitId: habit.id)
            descriptorByKey[key] = descriptor

            let createdAt = post.created_at ?? Date()
            var builder = builders[key] ?? EntryBuilder(dateKey: VisionFeedMapping.dateKey(from: createdAt))
            builder.dateKey = VisionFeedMapping.dateKey(from: createdAt)
            let panel = HabitPanel(
                id: post.id?.uuidString ?? UUID().uuidString,
                habitId: post.vision_id,
                habitName: habitNames[post.vision_id] ?? descriptor.name,
                backURL: post.image_url_back,
                frontURL: post.image_url_front,
                createdAt: createdAt
            )
            builder.panels.append(panel)
            if createdAt > builder.lastEventAt {
                builder.lastEventAt = createdAt
                builder.latestPostId = post.id
                builder.primaryHabitId = post.vision_id
            }
            if let captureId = post.vision_capture_id, builder.captureId == nil {
                builder.captureId = captureId
            }
            builders[key] = builder
        }

        let activeMap = activeGroupActivity(statuses: statuses, habitMap: habitMap)
        for (key, timestamp) in activeMap {
            if var existing = builders[key] {
                existing.hasIncomplete = true
                if timestamp > existing.lastEventAt {
                    existing.lastEventAt = timestamp
                }
                builders[key] = existing
            } else {
                var builder = EntryBuilder(dateKey: defaultDayKey)
                builder.hasIncomplete = true
                builder.lastEventAt = timestamp
                builders[key] = builder
                if descriptorByKey[key] == nil {
                    descriptorByKey[key] = VisionDescriptor(groupId: key.groupId, userId: key.userId, name: "Vision", emoji: nil, defaultHabitId: nil)
                }
            }
        }

        integrateBoosts(
            boosts: boosts,
            builders: &builders,
            descriptorByKey: &descriptorByKey,
            habitMap: habitMap,
            viewerId: viewerId,
            defaultDayKey: defaultDayKey
        )

        let profileDict = Dictionary(uniqueKeysWithValues: profiles.map { ($0.id.uuidString.lowercased(), $0) })
        var results: [VisionFeedEntry] = []

        for (key, builder) in builders {
            guard var descriptor = descriptorByKey[key] else { continue }
            guard let profile = profileDict[key.userId.uuidString.lowercased()] else { continue }
            if descriptor.name.isEmpty { descriptor.name = "Vision" }
            var panels = builder.panels
            if panels.count > 1 {
                panels.sort { $0.createdAt > $1.createdAt }
            }
            var lastEvent = builder.lastEventAt
            if lastEvent == .distantPast {
                lastEvent = Date()
            }
            let primaryHabitId = builder.primaryHabitId ?? descriptor.defaultHabitId ?? descriptor.groupId
            if key.userId == viewerId && panels.isEmpty {
                continue
            }
            let latestPostId = builder.latestPostId
            let likeCount: Int
            let isLiked: Bool
            if let captureId = builder.captureId,
               let count = likesInfo.captureCounts[captureId] {
                likeCount = count
                isLiked = likesInfo.captureLiked.contains(captureId)
            } else if let postId = latestPostId {
                likeCount = likesInfo.postCounts[postId] ?? 0
                isLiked = likesInfo.postLiked.contains(postId)
            } else {
                likeCount = 0
                isLiked = false
            }
            let entry = VisionFeedEntry(
                id: "\(key.userId.uuidString)-\(descriptor.groupId.uuidString)-\(builder.dateKey)",
                user: .init(id: key.userId, username: profile.username, displayName: profile.displayName, avatarURL: profile.profile_image_url),
                vision: .init(id: primaryHabitId, name: descriptor.name, emoji: descriptor.emoji),
                visionGroupId: descriptor.groupId,
                dateKey: builder.dateKey,
                captureId: builder.captureId,
                panels: panels,
                hasIncomplete: builder.hasIncomplete,
                boostCount: builder.boostCount,
                hasBoosted: builder.hasBoosted,
                lastEventAt: lastEvent,
                isLiked: isLiked,
                likeCount: likeCount,
                latestPostId: latestPostId
            )
            results.append(entry)
        }

        return results
    }

    // MARK: - Vision capture backfill

    private struct CaptureKey: Hashable {
        let userId: UUID
        let groupId: UUID
        let dayKey: String
    }

    private func backfillCapturesIfNeeded(
        posts: [SupabaseManager.PostModel],
        habits: [HabitHeaderRow],
        viewerId: UUID
    ) async -> [SupabaseManager.PostModel] {
        guard !posts.isEmpty else { return posts }

        var mutablePosts = posts
        let habitMap = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, $0) })

        var keys: [CaptureKey: [Int]] = [:]

        for (index, post) in mutablePosts.enumerated() {
            guard post.user_id == viewerId,
                  post.vision_capture_id == nil,
                  let createdAt = post.created_at,
                  let habit = habitMap[post.vision_id] else { continue }

            let groupId = habit.vision_group_id ?? habit.id
            let dayKey = createdAt.tv_dayKey()
            let key = CaptureKey(userId: post.user_id, groupId: groupId, dayKey: dayKey)
            keys[key, default: []].append(index)
        }

        guard !keys.isEmpty else { return mutablePosts }

        var captureByKey: [CaptureKey: VisionCaptureModel] = [:]

        for (key, _) in keys {
            do {
                let capture = try await captureService.ensureCapture(
                    userId: key.userId,
                    visionGroupId: key.groupId,
                    dayKey: key.dayKey
                )
                captureByKey[key] = capture
            } catch {
#if DEBUG
                print("❌ [VisionFeedService] ensureCapture failed for key=\(key) error=\(error.localizedDescription)")
#endif
            }
        }

        var updatePairs: [(postId: UUID, captureId: UUID)] = []

        for (key, indices) in keys {
            guard let capture = captureByKey[key] else { continue }
            for index in indices {
                guard let postId = mutablePosts[index].id else { continue }
                mutablePosts[index].vision_capture_id = capture.id
                updatePairs.append((postId: postId, captureId: capture.id))
            }
        }

        if !updatePairs.isEmpty {
        
            Task.detached {
                for pair in updatePairs {
                    do {
                        try await self.socialRepository.updatePostCaptureId(postId: pair.postId, captureId: pair.captureId)
                    } catch {
#if DEBUG
                        print("⚠️ [VisionFeedService] backfill update failed for post=\(pair.postId) error=\(error.localizedDescription)")
#endif
                    }
                }
            }
        }

        return mutablePosts
    }

    private func activeGroupActivity(statuses: [HabitStatusRow], habitMap: [UUID: HabitHeaderRow]) -> [VisionGroupKey: Date] {
        var map: [VisionGroupKey: Date] = [:]
        for row in statuses {
            guard let habit = habitMap[row.habit_id] else { continue }
            let groupId = habit.vision_group_id ?? habit.id
            let key = VisionGroupKey(userId: row.user_id, groupId: groupId)
            guard row.completed != true else { continue }
            let timestamp = row.start_at ?? Date()
            map[key] = max(map[key] ?? .distantPast, timestamp)
        }
        return map
    }

    private func integrateBoosts(
        boosts: [BoostFullRow],
        builders: inout [VisionGroupKey: EntryBuilder],
        descriptorByKey: inout [VisionGroupKey: VisionDescriptor],
        habitMap: [UUID: HabitHeaderRow],
        viewerId: UUID,
        defaultDayKey: String
    ) {
        var boosterSets: [VisionGroupKey: Set<UUID>] = [:]
        for row in boosts {
            guard let habit = habitMap[row.vision_id] else { continue }
            let groupId = habit.vision_group_id ?? habit.id
            let key = VisionGroupKey(userId: row.user_id, groupId: groupId)
            if descriptorByKey[key] == nil {
                descriptorByKey[key] = VisionDescriptor(groupId: groupId, userId: row.user_id, name: habit.title ?? "Vision", emoji: habit.emoji, defaultHabitId: habit.id)
            }
            var builder = builders[key] ?? EntryBuilder(dateKey: row.day_key)
            var set = boosterSets[key] ?? []
            if !set.contains(row.booster_id) {
                builder.boostCount += 1
                set.insert(row.booster_id)
            }
            boosterSets[key] = set
            if row.booster_id == viewerId {
                builder.hasBoosted = true
            }
            if builder.dateKey.isEmpty {
                builder.dateKey = row.day_key
            }
            if builder.lastEventAt == .distantPast, let createdAt = row.created_at {
                builder.lastEventAt = createdAt
            }
            builders[key] = builder
        }
    }

    private struct LikesInfo {
        var captureCounts: [UUID: Int]
        var captureLiked: Set<UUID>
        var postCounts: [UUID: Int]
        var postLiked: Set<UUID>
    }

    private func fetchLikesInfo(posts: [SupabaseManager.PostModel], viewerId: UUID) async throws -> LikesInfo {
        var captureCounts: [UUID: Int] = [:]
        var captureLiked: Set<UUID> = []
        var postCounts: [UUID: Int] = [:]
        var postLiked: Set<UUID> = []

        let captureIds = Array(Set(posts.compactMap { $0.vision_capture_id }))
        if !captureIds.isEmpty {
            let rows = try await self.socialRepository.fetchLikesByCaptures(captureIds: captureIds)
            for row in rows {
                captureCounts[row.vision_capture_id, default: 0] += 1
                if row.user_id == viewerId {
                    captureLiked.insert(row.vision_capture_id)
                }
            }
        }

        let fallbackPostIds = posts
            .filter { $0.vision_capture_id == nil }
            .compactMap { $0.id }
        if !fallbackPostIds.isEmpty {
            let rows = try await self.socialRepository.fetchLikesByPosts(postIds: fallbackPostIds)
            for row in rows {
                postCounts[row.post_id, default: 0] += 1
                if row.user_id == viewerId {
                    postLiked.insert(row.post_id)
                }
            }
        }

        return LikesInfo(
            captureCounts: captureCounts,
            captureLiked: captureLiked,
            postCounts: postCounts,
            postLiked: postLiked
        )
    }

    // MARK: Local DTOs
    private struct VisionGroupKey: Hashable {
        let userId: UUID
        let groupId: UUID
    }
    private struct VisionDescriptor {
        let groupId: UUID
        let userId: UUID
        var name: String
        var emoji: String?
        var defaultHabitId: UUID?
    }
    private struct EntryBuilder {
        var panels: [HabitPanel]
        var lastEventAt: Date
        var latestPostId: UUID?
        var dateKey: String
        var hasIncomplete: Bool
        var primaryHabitId: UUID?
        var boostCount: Int
        var hasBoosted: Bool
        var captureId: UUID?

        init(dateKey: String) {
            self.panels = []
            self.lastEventAt = .distantPast
            self.latestPostId = nil
            self.dateKey = dateKey
            self.hasIncomplete = false
            self.primaryHabitId = nil
            self.boostCount = 0
            self.hasBoosted = false
            self.captureId = nil
        }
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
