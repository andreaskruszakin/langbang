import Foundation
import SwiftUI
import Combine
import Realtime

// MARK: - Habit Items Cache (Singleton)

/// Global cache for habit items to enable instant loading
actor HabitItemsCache {
    static let shared = HabitItemsCache()
    
    private var cachedItems: [PostCompletionViewModel.HabitItem] = []
    private var lastFetchDate: Date?
    private let ttl: TimeInterval = 60 // 1 minute TTL
    
    private init() {}
    
    func get() -> [PostCompletionViewModel.HabitItem]? {
        guard let lastFetch = lastFetchDate,
              Date().timeIntervalSince(lastFetch) < ttl,
              !cachedItems.isEmpty else {
            return nil
        }
        return cachedItems
    }
    
    func set(_ items: [PostCompletionViewModel.HabitItem]) {
        cachedItems = items
        lastFetchDate = Date()
    }
    
    func invalidate() {
        cachedItems = []
        lastFetchDate = nil
    }
}

// ViewModel for PostCompletionView: loads habits, manages selection and selector state
@MainActor
final class PostCompletionViewModel: ObservableObject {
    struct HabitItem: Identifiable, Equatable, Sendable {
        /// Underlying habit id
        let id: UUID
        /// Vision group id for this habit (falls back to habit id when no group)
        let visionGroupId: UUID
        let title: String // emoji + ACTION
    }

    @Published var habitItems: [HabitItem] = []
    /// Stores the selected habit id (not the vision group id).
    @Published var selectedVisionId: UUID?
    @Published var isExpanded: Bool = false
    @Published var dragX: CGFloat = 0
    @Published var isLoading: Bool = false

    @AppStorage("pc_lastVisionId") private var lastVisionIdString: String = ""

    private let service: HabitsFeedService
    private let supabase = SupabaseManager.shared
    private var habitsSubscription: RealtimeSubscription?
    private var cancellables: Set<AnyCancellable> = []
    private var loadTask: Task<Void, Never>?

    init(service: HabitsFeedService = SupabaseHabitsFeedService()) {
        self.service = service

        NotificationCenter.default.publisher(for: .habitCreated)
            .sink { [weak self] _ in
                Task { await HabitItemsCache.shared.invalidate() }
                self?.loadHabits()
            }
            .store(in: &cancellables)
        
        NotificationCenter.default.publisher(for: .habitUpdated)
            .sink { [weak self] _ in
                Task { await HabitItemsCache.shared.invalidate() }
                self?.loadHabits()
            }
            .store(in: &cancellables)
        
        NotificationCenter.default.publisher(for: .habitDeleted)
            .sink { [weak self] _ in
                Task { await HabitItemsCache.shared.invalidate() }
                self?.loadHabits()
            }
            .store(in: &cancellables)
    }

    deinit {
        let subscription = habitsSubscription
        Task {
            await subscription?.cancel(reason: "pcvm-deinit")
        }
    }

    func onAppear() {
        loadHabits()
        subscribeToHabits()
    }

    func onDisappear() {
        loadTask?.cancel()
        let subscription = habitsSubscription
        habitsSubscription = nil
        Task {
            await subscription?.cancel(reason: "pcvm-disappear")
        }
    }

    func loadHabits() {
        loadTask?.cancel()
        loadTask = Task { @MainActor [weak self] in
            guard let self else { return }
            
            // Try cache first for instant display
            if let cached = await HabitItemsCache.shared.get() {
                self.habitItems = cached
                self.restoreSelection(from: cached)
                // Still fetch fresh data in background
                await self.fetchHabitsInBackground()
            } else {
                isLoading = true
                await self.fetchHabits()
                isLoading = false
            }
        }
    }

    private func fetchHabits() async {
        do {
            let bundle = try await service.loadDay(date: Date())
            let items = apply(bundle: bundle)
            await HabitItemsCache.shared.set(items)
        } catch {
#if DEBUG
            print("❌ [PostCompletionViewModel] load habits failed: \(error.localizedDescription)")
#endif
        }
    }
    
    private func fetchHabitsInBackground() async {
        do {
            let bundle = try await service.loadDay(date: Date())
            let items = apply(bundle: bundle)
            await HabitItemsCache.shared.set(items)
        } catch {
#if DEBUG
            print("❌ [PostCompletionViewModel] background refresh failed: \(error.localizedDescription)")
#endif
        }
    }

    private func apply(bundle: HabitDayBundle) -> [HabitItem] {
        let combined = bundle.now + bundle.upcoming + bundle.completed
        var unique: [UUID: HabitInstance] = [:]
        for item in combined {
            unique[item.id] = item
        }
        let sorted = unique.values.sorted { a, b in
            a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
        let items = sorted.map { Self.makeHabitItem(from: $0) }
        habitItems = items
        restoreSelection(from: items)
        return items
    }
    
    private func restoreSelection(from items: [HabitItem]) {
        if selectedVisionId == nil || !items.contains(where: { $0.id == selectedVisionId }) {
            if let saved = UUID(uuidString: lastVisionIdString), items.contains(where: { $0.id == saved }) {
                selectedVisionId = saved
            } else {
                selectedVisionId = items.first?.id
            }
        }
    }

    private static func makeHabitItem(from instance: HabitInstance) -> HabitItem {
        let emoji = instance.emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = instance.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = emoji.isEmpty ? name : "\(emoji) \(name)"
        let groupId = instance.visionGroupId ?? instance.id
        return HabitItem(id: instance.id, visionGroupId: groupId, title: label.isEmpty ? "Habit" : label)
    }

    func selectVision(_ visionId: UUID) {
        guard selectedVisionId != visionId else { return }
        selectedVisionId = visionId
        lastVisionIdString = visionId.uuidString
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func beginDrag() { withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) { isExpanded = true } }
    func updateDrag(_ translation: CGFloat) { dragX = translation }
    func endDrag(predicted: CGFloat) {
        // Snap back collapsed; selection is kept as chosen via onSelect
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            isExpanded = false
            dragX = 0
        }
    }
}

// MARK: - Realtime
extension PostCompletionViewModel {
    private func subscribeToHabits() {
        guard habitsSubscription == nil else { return }
        guard let userId = supabase.currentUser?.id else { return }
        let filter = "user_id=eq.\(userId.uuidString)"
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let key = RealtimeChannelKey(schema: "public", table: "habits", filter: filter)
                let subscription = try await supabase.realtimeRegistry.makeSubscription(key: key, source: "PostCompletionViewModel") { channel in
                    channel.onPostgresChange(InsertAction.self, schema: "public", table: "habits", filter: filter) { [weak self] _ in
                        Task { @MainActor [weak self] in
                            await HabitItemsCache.shared.invalidate()
                            await self?.debouncedReload()
                        }
                    }
                    channel.onPostgresChange(UpdateAction.self, schema: "public", table: "habits", filter: filter) { [weak self] _ in
                        Task { @MainActor [weak self] in
                            await HabitItemsCache.shared.invalidate()
                            await self?.debouncedReload()
                        }
                    }
                    channel.onPostgresChange(DeleteAction.self, schema: "public", table: "habits", filter: filter) { [weak self] _ in
                        Task { @MainActor [weak self] in
                            await HabitItemsCache.shared.invalidate()
                            await self?.debouncedReload()
                        }
                    }
                }
                await MainActor.run {
                    self.habitsSubscription = subscription
                }
            } catch {
#if DEBUG
                print("❌ [PostCompletionViewModel] realtime subscribe failed: \(error.localizedDescription)")
#endif
            }
        }
    }

    private func debouncedReload() async {
        try? await Task.sleep(nanoseconds: 150_000_000)
        await fetchHabits()
    }
}

// MARK: - Preload API
extension PostCompletionViewModel {
    /// Call this early (e.g., when camera opens) to warm up the cache
    static func preloadHabits() {
        Task {
            let service = SupabaseHabitsFeedService()
            do {
                let bundle = try await service.loadDay(date: Date())
                let combined = bundle.now + bundle.upcoming + bundle.completed
                var unique: [UUID: HabitInstance] = [:]
                for item in combined { unique[item.id] = item }
                let sorted = unique.values.sorted { a, b in
                    a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
                }
                let items = sorted.map { makeHabitItem(from: $0) }
                await HabitItemsCache.shared.set(items)
#if DEBUG
                print("✅ [PostCompletionViewModel] Preloaded \(items.count) habits")
#endif
            } catch {
#if DEBUG
                print("❌ [PostCompletionViewModel] Preload failed: \(error.localizedDescription)")
#endif
            }
        }
    }
}
