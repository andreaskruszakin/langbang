import Foundation
import SwiftUI
import Combine

@MainActor
final class ProfileViewModel: ObservableObject {
    struct VisionSummary: Identifiable, Equatable {
        let id: UUID
        let title: String
        let emoji: String
        let progressText: String
    }

    struct PostItem: Identifiable, Equatable {
        let id: UUID
        let backURL: String
        let frontURL: String
        let isPinned: Bool
        let likeCount: Int
        let createdAt: Date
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
    private let analytics: AnalyticsServiceProtocol
    private let visionsService: VisionServiceProtocol

    init(analytics: AnalyticsServiceProtocol = AnalyticsService.shared,
         visionsService: VisionServiceProtocol = VisionService.shared) {
        self.analytics = analytics
        self.visionsService = visionsService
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
        guard let uid = manager.currentUser?.id else { return }
        do {
            let items = try await visionsService.fetchUserVisions(uid)
            let summaries: [VisionSummary] = items.prefix(2).map { v in
                VisionSummary(id: v.id, title: v.title, emoji: v.emoji, progressText: "\(Int(round(v.progress*5)))/5 habits")
            }
            self.visions = summaries
        } catch { }
    }

    private func loadMetrics() async {
        guard let uid = manager.currentUser?.id else { return }
        do {
            async let s = analytics.dayStreak(for: uid)
            async let h = analytics.habitsDoneToday(for: uid)
            let (streak, done) = try await (s, h)
            self.streakDays = streak
            self.habitsDone = done
        } catch { }
    }

    private func loadPosts() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            manager.fetchUserPosts { models, _ in
                // Hop to the main actor for published state updates
                Task { @MainActor in
                    if let models = models {
                        let mapped: [PostItem] = models.compactMap { m in
                            guard let id = m.id else { return nil }
                            return PostItem(
                                id: id,
                                backURL: m.image_url_back,
                                frontURL: m.image_url_front,
                                isPinned: m.is_pinned ?? false,
                                likeCount: 0,
                                createdAt: m.created_at ?? Date()
                            )
                        }
                        self.posts = mapped
                    } else {
                        self.posts = []
                    }
                    cont.resume()
                }
            }
        }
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
        let hasName = !(trimmedUsername.isEmpty && trimmedDisplayName.isEmpty)
        withAnimation(.easeInOut(duration: 0.2)) {
            self.isNameLoaded = hasName
        }
        #if DEBUG
        print("[ProfileViewModel] applied displayName='\(self.displayName)' username='\(self.username)' profileImageUrl=\(profile.profileImageUrl ?? "nil")")
        #endif
    }
}


