import Foundation
import SwiftUI
import Combine

@MainActor
final class ProfileViewModel: ObservableObject {
    struct VisionSummary: Identifiable, Equatable {
        let id: UUID
        let title: String
        let emoji: String
        let completed: Int
        let total: Int

        var progressRatio: Double {
            guard total > 0 else { return 0 }
            return min(max(Double(completed) / Double(total), 0), 1)
        }

        var progressText: String {
            "\(completed)/\(total) habits"
        }
    }

    struct PostItem: Identifiable, Equatable {
        let id: UUID
        let backURL: String
        let frontURL: String?
        let likeCount: Int
        let createdAt: Date
        let captureId: UUID?
        let visionId: UUID
    }

    private struct HabitMeta {
        let habitId: UUID
        let habitTitle: String
        let habitEmoji: String?
        let visionGroupId: UUID
        let visionGroupName: String?
        let visionGroupEmoji: String?
    }

    @Published var displayName: String = ""
    @Published var username: String = ""
    @Published var avatarURL: String?
    @Published var userId: String = ""
    @Published var streakDays: Int = 0
    @Published var habitsDone: Int = 0
    @Published var visions: [VisionSummary] = []
    @Published var posts: [PostItem] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var isNameLoaded: Bool = false

    private let manager = SupabaseManager.shared
    private var cancellables: Set<AnyCancellable> = []
    private var habitMetaById: [UUID: HabitMeta] = [:]

    init() {
        bindProfileUpdates()
    }

    func onAppear() {
        if posts.isEmpty { Task { await loadAll() } }
    }

    func refresh() { Task { await loadAll(force: true) } }

    private func loadAll(force: Bool = false) async {
        isLoading = true
        defer { isLoading = false }
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadProfile() }
            group.addTask { await self.loadVisionsProgress() }
            group.addTask { await self.loadPosts() }
            group.addTask { await self.loadMetrics() }
        }
    }

    private func loadProfile() async {
        if let p = manager.userProfile {
            await MainActor.run { apply(profile: p) }
        }
        guard let uid = manager.currentUser?.id else { return }
        do {
            let p = try await manager.profileService.fetchProfile(id: uid)
            await MainActor.run {
                if let p { apply(profile: p) }
            }
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    private func loadVisionsProgress() async {
        guard let uid = manager.currentUser?.id else {
            self.visions = []
            return
        }
        do {
            async let groupsTask = manager.client
                .from("vision_groups")
                .select("id,name,emoji,created_at")
                .eq("user_id", value: uid.uuidString.lowercased())
                .order("created_at", ascending: false)
                .execute()

            async let habitsTask = manager.client
                .from("habits")
                .select("id,vision_group_id")
                .eq("user_id", value: uid.uuidString.lowercased())
                .execute()

            async let statusesTask = manager.client
                .from("v_habits_in_progress")
                .select("habit_id,completed,day_key")
                .eq("user_id", value: uid.uuidString.lowercased())
                .eq("day_key", value: Date().tv_dayKey())
                .execute()

            let (groupsResponse, habitsResponse, statusesResponse) = try await (groupsTask, habitsTask, statusesTask)
            let decoder = JSONDecoder.tv()
            struct GroupRow: Decodable {
                let id: UUID
                let name: String?
                let emoji: String?
            }
            struct HabitRow: Decodable {
                let id: UUID
                let vision_group_id: UUID?
            }
            struct StatusRow: Decodable {
                let habit_id: UUID
                let completed: Bool?
            }
            let groups = try decoder.decode([GroupRow].self, from: groupsResponse.data)
            let habits = try decoder.decode([HabitRow].self, from: habitsResponse.data)
            let statuses = try decoder.decode([StatusRow].self, from: statusesResponse.data)

            var habitCounts: [UUID: Int] = [:]
            var habitGroupMap: [UUID: UUID] = [:]
            for habit in habits {
                let key = habit.vision_group_id ?? habit.id
                habitCounts[key, default: 0] += 1
                habitGroupMap[habit.id] = key
            }

            var completedCounts: [UUID: Int] = [:]
            for status in statuses where status.completed == true {
                if let group = habitGroupMap[status.habit_id] {
                    completedCounts[group, default: 0] += 1
                }
            }

            let summaries: [VisionSummary] = groups.compactMap { group in
                let title = normalizedTitle(group.name, fallback: "Vision")
                let emoji = (group.emoji?.isEmpty == false) ? group.emoji! : "✨"
                let total = habitCounts[group.id] ?? 0
                guard total > 0 else { return nil }
                let completed = min(total, completedCounts[group.id] ?? 0)
                return VisionSummary(
                    id: group.id,
                    title: title,
                    emoji: emoji,
                    completed: completed,
                    total: total
                )
            }
            self.visions = summaries
        } catch {
#if DEBUG
            print("⚠️ [ProfileViewModel] loadVisionsProgress failed: \(error.localizedDescription)")
#endif
            self.visions = []
        }
    }

    private func normalizedTitle(_ raw: String?, fallback: String) -> String {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? fallback : trimmed
    }

    private func loadMetrics() async {
        guard let uid = manager.currentUser?.id else {
            self.streakDays = 0
            self.habitsDone = 0
            return
        }

        do {
            let response = try await manager.client
                .from("v_habits_in_progress")
                .select("day_key")
                .eq("user_id", value: uid.uuidString.lowercased())
                .eq("completed", value: true)
                .execute()

            struct CompletionRow: Decodable { let day_key: String }
            let rows = try JSONDecoder.tv().decode([CompletionRow].self, from: response.data)
            let uniqueDays = Set(rows.map { $0.day_key })
            self.streakDays = uniqueDays.count
            self.habitsDone = rows.count
        } catch {
#if DEBUG
            print("⚠️ [ProfileViewModel] loadMetrics failed: \(error.localizedDescription)")
#endif
            self.streakDays = 0
            self.habitsDone = 0
        }
    }

    private func loadPosts() async {
        guard let ownerUUID = UUID(uuidString: userId) ?? manager.currentUser?.id else {
            posts = []
            return
        }

        let models = await fetchUserPostsAsync(userId: ownerUUID)
        let meta = await fetchHabitMeta(for: ownerUUID)

        let mapped: [PostItem] = models.compactMap { m in
            guard let id = m.id else { return nil }
            return PostItem(
                id: id,
                backURL: m.image_url_back,
                frontURL: m.image_url_front,
                likeCount: 0,
                createdAt: m.created_at ?? Date(),
                captureId: m.vision_capture_id,
                visionId: m.vision_id
            )
        }

        self.habitMetaById = meta
        self.posts = mapped
    }

    private func bindProfileUpdates() {
        manager.$userProfile
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] profile in
                self?.apply(profile: profile)
            }
            .store(in: &cancellables)
    }

    @MainActor
    private func apply(profile: UserProfile) {
        self.userId = profile.id
        let trimmedUsername = profile.username.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDisplayName = profile.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.username = trimmedUsername
        self.displayName = trimmedDisplayName
        self.avatarURL = profile.profileImageUrl
        if let streak = profile.stats.dayStreak {
            self.streakDays = streak
        }
        if let done = profile.stats.habitsDone {
            self.habitsDone = done
        }
        let hasName = !(trimmedUsername.isEmpty && trimmedDisplayName.isEmpty)
        withAnimation(.easeInOut(duration: 0.2)) {
            self.isNameLoaded = hasName
        }
        #if DEBUG
        print("[ProfileViewModel] applied displayName='\(self.displayName)' username='\(self.username)' profileImageUrl=\(profile.profileImageUrl ?? "nil")")
        #endif
    }

    private func fetchUserPostsAsync(userId: UUID) async -> [SupabaseManager.PostModel] {
        await withCheckedContinuation { continuation in
            manager.fetchUserPosts(userId: userId) { models, _ in
                continuation.resume(returning: models ?? [])
            }
        }
    }

    private func fetchHabitMeta(for ownerId: UUID) async -> [UUID: HabitMeta] {
        do {
            let response = try await manager.client
                .from("habits")
                .select("id,title,emoji,vision_group_id")
                .eq("user_id", value: ownerId.uuidString)
                .execute()
            let decoder = JSONDecoder.tv()
            struct Row: Decodable {
                let id: UUID
                let title: String?
                let emoji: String?
                let vision_group_id: UUID?
            }
            struct VisionGroupRow: Decodable {
                let id: UUID
                let name: String?
                let emoji: String?
            }
            let rows = try decoder.decode([Row].self, from: response.data)
            let groupIds = Array(Set(rows.compactMap { $0.vision_group_id }))
            var groupsById: [UUID: VisionGroupRow] = [:]
            if !groupIds.isEmpty {
                let groupResponse = try await manager.client
                    .from("vision_groups")
                    .select("id,name,emoji")
                    .in("id", values: groupIds.map { $0.uuidString.lowercased() })
                    .execute()
                let groupDecoder = JSONDecoder.tv()
                let groupRows = try groupDecoder.decode([VisionGroupRow].self, from: groupResponse.data)
                groupsById = Dictionary(uniqueKeysWithValues: groupRows.map { ($0.id, $0) })
            }

            var meta: [UUID: HabitMeta] = [:]
            for row in rows {
                let groupId = row.vision_group_id ?? row.id
                let trimmed = row.title?.trimmingCharacters(in: .whitespacesAndNewlines)
                let habitTitle = trimmed.flatMap { $0.isEmpty ? nil : $0 } ?? "Habit"
                let group = groupsById[groupId]
                meta[row.id] = HabitMeta(
                    habitId: row.id,
                    habitTitle: habitTitle,
                    habitEmoji: row.emoji,
                    visionGroupId: groupId,
                    visionGroupName: group?.name,
                    visionGroupEmoji: group?.emoji
                )
            }
            return meta
        } catch {
#if DEBUG
            print("⚠️ [ProfileViewModel] fetchHabitMeta failed: \(error.localizedDescription)")
#endif
            return [:]
        }
    }

    func makeEntry(for post: PostItem) -> VisionFeedEntry? {
        let ownerUUID = UUID(uuidString: userId) ?? manager.currentUser?.id ?? post.id
        let user = VisionFeedEntry.User(
            id: ownerUUID,
            username: username,
            displayName: displayName,
            avatarURL: avatarURL
        )

        let meta = habitMetaById[post.visionId]
        let visionName = meta?.visionGroupName ?? meta?.habitTitle ?? "Habit"
        let visionEmoji = meta?.visionGroupEmoji ?? meta?.habitEmoji
        let vision = VisionFeedEntry.Vision(
            id: post.visionId,
            name: visionName,
            emoji: visionEmoji
        )
        let visionGroupId = meta?.visionGroupId ?? post.visionId

        let panel = HabitPanel(
            id: post.id.uuidString,
            habitId: post.visionId,
            habitName: meta?.habitTitle ?? vision.name,
            backURL: post.backURL,
            frontURL: post.frontURL,
            createdAt: post.createdAt
        )

        return VisionFeedEntry(
            id: "\(post.id.uuidString)-profile",
            user: user,
            vision: vision,
            visionGroupId: visionGroupId,
            dateKey: VisionFeedMapping.dateKey(from: post.createdAt),
            captureId: post.captureId,
            panels: [panel],
            hasIncomplete: false,
            boostCount: 0,
            hasBoosted: false,
            lastEventAt: post.createdAt,
            isLiked: false,
            likeCount: post.likeCount,
            latestPostId: post.id
        )
    }
    
    // MARK: - Delete Post
    
    func deletePost(_ post: PostItem) async {
        // Create the PostModel from PostItem
        let postModel = SupabaseManager.PostModel(
            id: post.id,
            user_id: UUID(uuidString: userId) ?? manager.currentUser?.id ?? UUID(),
            vision_id: post.visionId,
            image_url_back: post.backURL,
            image_url_front: post.frontURL,
            created_at: post.createdAt,
            vision_capture_id: post.captureId
        )
        
        await withCheckedContinuation { continuation in
            manager.deletePost(postModel) { [weak self] success, error in
                if success {
                    // Remove from local posts array
                    Task { @MainActor in
                        self?.posts.removeAll { $0.id == post.id }
                    }
                } else {
                    #if DEBUG
                    print("❌ [ProfileViewModel] deletePost failed: \(error ?? "unknown error")")
                    #endif
                }
                continuation.resume()
            }
        }
    }
}


