import Foundation
import SwiftUI
import Supabase
import Realtime
import Combine

// MARK: - ViewModel for HabitsView

@MainActor
final class HabitsViewModel: ObservableObject {
    /// Shared instance that persists across tab switches for instant loading.
    static let shared = HabitsViewModel()
    
    @Published var selectedDate: Date = Date()
    @Published var nowItems: [HabitInstance] = []
    @Published var upcomingItems: [HabitInstance] = []
    @Published var completedItems: [HabitInstance] = []
    /// Consecutive-day streak (up to `selectedDate`) where the user has
    /// completed at least one habit. Drives the "DAY STREAK" flame overlay.
    @Published var dayStreak: Int = 0
    /// Total number of unique days where at least one habit was completed (never resets).
    /// Used for the toolbar streak badge display.
    @Published var totalCompletedDays: Int = 0
    @Published var isLoading: Bool = false
    @Published var isStale: Bool = false
    @Published var error: String?
    /// True when we've successfully loaded but found no habits for the user
    @Published var hasNoHabits: Bool = false

    private let service: HabitsFeedService
    private var cache: [String: (date: Date, bundle: HabitDayBundle, progress: [DayProgress])] = [:]
    private let ttl: TimeInterval = 120
    private var realtimeSubscription: RealtimeSubscription?
    private var activeRealtimeDayKey: String?
    private var reloadDebounce: Task<Void, Never>?
    private var cancellables: Set<AnyCancellable> = []
    private var hasAnyHabits: Bool = false
    /// Tracks whether initial load has been triggered to prevent duplicate calls
    private var hasLoadedOnce: Bool = false
    /// Currently loading day key to deduplicate concurrent requests
    private var currentlyLoadingKey: String?
    /// Disk cache for instant loading on app restart
    private let diskCache = HabitsCache.shared

    let progressStore = DayProgressStore()

    init(service: HabitsFeedService = SupabaseHabitsFeedService()) {
        self.service = service

        // Refresh list when habits are created, updated, or deleted
        NotificationCenter.default.publisher(for: .habitCreated)
            .sink { [weak self] _ in
                guard let self else { return }
                Task {
                    // Clear hasNoHabits immediately so the empty state disappears
                    // before the network request completes
                    self.hasNoHabits = false
                    // Invalidate both memory and disk cache for the current day
                    self.invalidateCacheForCurrentDay()
                    await self.load(force: true)
                }
            }
            .store(in: &cancellables)
        
        for notification in [Notification.Name.habitUpdated, .habitDeleted] {
            NotificationCenter.default.publisher(for: notification)
                .sink { [weak self] _ in
                    guard let self else { return }
                    Task {
                        // Invalidate both memory and disk cache for the current day
                        self.invalidateCacheForCurrentDay()
                        await self.load(force: true)
                    }
                }
                .store(in: &cancellables)
        }
        
        // Try to load from disk cache immediately on init
        loadFromDiskCache()
    }
    
    /// Load cached data from disk for instant display.
    private func loadFromDiskCache() {
        guard let userId = SupabaseManager.shared.currentUser?.id.uuidString.lowercased() else { return }
        let dayKey = selectedDate.tv_dayKey()
        
        if let cached = diskCache.load(userId: userId, dayKey: dayKey) {
            apply(bundle: cached.bundle, dayProgress: cached.progress)
            hasLoadedOnce = true
            hasAnyHabits = !(cached.bundle.now.isEmpty && cached.bundle.upcoming.isEmpty && cached.bundle.completed.isEmpty)
            #if DEBUG
            print("✅ [HabitsViewModel] Loaded from disk cache instantly")
            #endif
        }
    }

    func onAppear() {
        // Always attempt to load on appear - this ensures habits show even if
        // initial load failed or user has newly created habits
        Task {
            // If we've loaded before and have habits, just refresh realtime
            if hasLoadedOnce && hasAnyHabits {
                if realtimeSubscription == nil {
                    subscribeRealtime(for: selectedDate)
                }
                // Still do a background refresh to catch any new habits
                await load()
            } else {
                // First load or previous load returned empty - always try
                hasLoadedOnce = true
                await load()
            }
            await refreshDayStreak(asOf: selectedDate)
            await refreshTotalCompletedDays()
        }
    }

    func onChangeDay(_ day: Date) {
        // Skip if same day selected
        let newKey = day.tv_dayKey()
        let oldKey = selectedDate.tv_dayKey()
        guard newKey != oldKey else { return }

        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            selectedDate = day
        }
        subscribeRealtime(for: day)
        Task {
            await load()
            await refreshDayStreak(asOf: day)
            // Note: totalCompletedDays doesn't need refresh on day change
            // since it's a cumulative count, not day-specific
        }
    }

    func refresh() {
        Task {
            // Add minimum delay so pull-to-refresh spinner is visible
            async let loadTask: () = load(force: true)
            async let minDelay: () = { try? await Task.sleep(nanoseconds: 400_000_000) }() // 400ms minimum
            _ = await (loadTask, minDelay)
        }
    }

    func stopRealtime(reason: String = "teardown") {
        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.releaseRealtime(reason: reason)
        }
    }

    deinit {
        let subscription = realtimeSubscription
        Task {
            await subscription?.cancel(reason: "deinit")
        }
    }

    func start(habitId: UUID) {
        Task {
            do {
                try await service.start(habitId: habitId, date: selectedDate)
                await load(force: true)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    func complete(habitId: UUID) {
        Task {
            do {
                _ = try await service.complete(habitId: habitId, date: selectedDate)
                await load(force: true)
                await refreshDayStreak(asOf: selectedDate)
                await refreshTotalCompletedDays()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
    
    /// Deletes a habit permanently from the backend.
    func deleteHabit(habitId: UUID) async throws {
        let habitService = HabitService(
            client: SupabaseManager.shared.client,
            getCurrentUserId: { SupabaseManager.shared.currentUser?.id }
        )
        try await habitService.deleteHabit(id: habitId)
        // Cancel any local notifications for this habit
        NotificationsManager.cancelForHabit(identifier: habitId.uuidString)
        // Notify other parts of the app
        NotificationCenter.default.post(name: .habitDeleted, object: habitId)
        // Reload the list
        await load(force: true)
    }

    func updateTrackProgress(habitId: UUID, ratio: Double) {
        Task {
            do {
                try await service.setTrackProgress(habitId: habitId, date: selectedDate, ratio: ratio)
                await load(force: true)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    // MARK: - Loading
    func load(force: Bool = false) async {
        let key = selectedDate.tv_dayKey()

        // Deduplicate: skip if already loading this key (unless forced)
        if !force, currentlyLoadingKey == key { return }

        // Check memory cache first (instant apply, no network) - but only if not forced
        if !force, let cached = cache[key], Date().timeIntervalSince(cached.date) < ttl {
            apply(bundle: cached.bundle, dayProgress: cached.progress)
            return
        }
        
        // Check disk cache if memory cache missed and we have no data showing
        let hasDataShowing = !(nowItems.isEmpty && upcomingItems.isEmpty && completedItems.isEmpty)
        if !force && !hasDataShowing {
            if let userId = SupabaseManager.shared.currentUser?.id.uuidString.lowercased(),
               let diskCached = diskCache.load(userId: userId, dayKey: key) {
                apply(bundle: diskCached.bundle, dayProgress: diskCached.progress)
                // Continue to fetch fresh data in background
            }
        }

        currentlyLoadingKey = key
        // Only show loading if we have no data to display
        let shouldShowLoading = nowItems.isEmpty && upcomingItems.isEmpty && completedItems.isEmpty
        if shouldShowLoading {
            isLoading = true
        }
        error = nil

        do {
            let (bundle, progress) = try await service.loadDayWithProgress(date: selectedDate)
            // Only apply if we're still on the same day (user might have switched)
            guard selectedDate.tv_dayKey() == key else {
                currentlyLoadingKey = nil
                isLoading = false
                return
            }
            cache[key] = (Date(), bundle, progress)
            apply(bundle: bundle, dayProgress: progress)
            isLoading = false
            isStale = false

            // Save to disk cache for next app launch
            if let userId = SupabaseManager.shared.currentUser?.id.uuidString.lowercased() {
                diskCache.save(userId: userId, dayKey: key, bundle: bundle, progress: progress)
            }

            // Track if user has no habits at all
            let totalHabits = bundle.now.count + bundle.upcoming.count + bundle.completed.count
            hasNoHabits = totalHabits == 0 && hasLoadedOnce
        } catch {
            #if DEBUG
            print("❌ [HabitsViewModel] load error: \(error)")
            #endif
            self.error = error.localizedDescription
            isLoading = false
            isStale = true
            // Don't set hasNoHabits on error - we don't know if they have habits
        }
        currentlyLoadingKey = nil
    }

    private func apply(bundle: HabitDayBundle, dayProgress: [DayProgress]) {
        let previousHasHabits = hasAnyHabits
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            nowItems = bundle.now
            upcomingItems = bundle.upcoming
            completedItems = bundle.completed
            progressStore.update(progresses: dayProgress)
            // Ensure the selected day's progress matches the on-screen bundle counts
            let totalForSelected = bundle.now.count + bundle.upcoming.count + bundle.completed.count
            if totalForSelected > 0 {
                let override = DayProgress(
                    dayKey: bundle.dateKey,
                    total: totalForSelected,
                    completed: bundle.completed.count
                )
                progressStore.upsert(override)
            }
        }
#if DEBUG
        progressStore.logDebugSnapshot(prefix: "apply")
        print("[HabitsViewModel] apply now=\(nowItems.count) upcoming=\(upcomingItems.count) completed=\(completedItems.count)")
#endif
        hasAnyHabits = !(nowItems.isEmpty && upcomingItems.isEmpty && completedItems.isEmpty)

        if hasAnyHabits {
            if !previousHasHabits {
                subscribeRealtime(for: selectedDate)
            }
        } else if realtimeSubscription != nil {
            Task { await releaseRealtime(reason: "no-habits") }
        }
    }
    
    /// Invalidate both memory and disk cache for the current day.
    private func invalidateCacheForCurrentDay() {
        let dayKey = selectedDate.tv_dayKey()
        cache.removeValue(forKey: dayKey)
        if let userId = SupabaseManager.shared.currentUser?.id.uuidString.lowercased() {
            diskCache.invalidate(userId: userId, dayKey: dayKey)
        }
    }


    // MARK: - Realtime
    private func releaseRealtime(reason: String) async {
        guard let subscription = realtimeSubscription else { return }
        realtimeSubscription = nil
        activeRealtimeDayKey = nil
        await subscription.cancel(reason: reason)
    }

    private func subscribeRealtime(for day: Date) {
        let dayKey = day.tv_dayKey()
        guard !dayKey.isEmpty else { return }
        guard hasAnyHabits else {
            Task { await releaseRealtime(reason: "no-habits") }
            return
        }
        let manager = SupabaseManager.shared

        // Avoid re-subscribing if we're already watching the same day.
        if activeRealtimeDayKey == dayKey, realtimeSubscription != nil {
            return
        }

        Task { [weak self] in
            guard let self else { return }
            await self.releaseRealtime(reason: "switch-day")
            let key = RealtimeChannelKey(schema: "public", table: "habit_occurrences+habit_progress", filter: "day_key=eq.\(dayKey)")
            do {
                let subscription = try await manager.realtimeRegistry.makeSubscription(key: key, source: "HabitsViewModel") { channel in
                    channel.onPostgresChange(InsertAction.self, schema: "public", table: "habit_occurrences", filter: "day_key=eq.\(dayKey)") { [weak self] _ in
                        Task { @MainActor in self?.scheduleReload() }
                    }
                    channel.onPostgresChange(UpdateAction.self, schema: "public", table: "habit_occurrences", filter: "day_key=eq.\(dayKey)") { [weak self] _ in
                        Task { @MainActor in self?.scheduleReload() }
                    }
                    channel.onPostgresChange(DeleteAction.self, schema: "public", table: "habit_occurrences", filter: "day_key=eq.\(dayKey)") { [weak self] _ in
                        Task { @MainActor in self?.scheduleReload() }
                    }
                    channel.onPostgresChange(InsertAction.self, schema: "public", table: "habit_progress") { [weak self] _ in
                        Task { @MainActor in self?.scheduleReload() }
                    }
                    channel.onPostgresChange(UpdateAction.self, schema: "public", table: "habit_progress") { [weak self] _ in
                        Task { @MainActor in self?.scheduleReload() }
                    }
                }
                await MainActor.run {
                    self.realtimeSubscription = subscription
                    self.activeRealtimeDayKey = dayKey
                }
            } catch {
                #if DEBUG
                print("[HabitsViewModel] Failed to subscribe realtime: \(error.localizedDescription)")
                #endif
            }
        }
    }

    private func scheduleReload() {
        reloadDebounce?.cancel()
        reloadDebounce = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            await self?.load(force: true)
        }
    }

    func fraction(for dayKey: String) -> Double {
        progressStore.fraction(for: dayKey)
    }

    // MARK: - Streaks

    /// Refreshes the user's day-streak value (consecutive days with at least
    /// one completed habit) as of the given date.
    func refreshDayStreak(asOf date: Date) async {
        guard let userId = SupabaseManager.shared.currentUser?.id else { return }
        do {
            let value = try await AnalyticsService.shared.dayStreak(for: userId, asOf: date)
            dayStreak = max(0, value)
        } catch {
            #if DEBUG
            print("⚠️ [HabitsViewModel] refreshDayStreak failed: \(error.localizedDescription)")
            #endif
        }
    }

    /// Refreshes the total number of unique days where at least one habit was completed.
    /// This value never resets (unlike consecutive streak) and matches ProfileView logic.
    func refreshTotalCompletedDays() async {
        guard let userId = SupabaseManager.shared.currentUser?.id else { return }
        do {
            let response = try await SupabaseManager.shared.client
                .from("v_habits_in_progress")
                .select("day_key")
                .eq("user_id", value: userId.uuidString.lowercased())
                .eq("completed", value: true)
                .execute()

            struct CompletionRow: Decodable { let day_key: String }
            let rows = try JSONDecoder.tv().decode([CompletionRow].self, from: response.data)
            let uniqueDays = Set(rows.map { $0.day_key })
            totalCompletedDays = uniqueDays.count
        } catch {
            #if DEBUG
            print("⚠️ [HabitsViewModel] refreshTotalCompletedDays failed: \(error.localizedDescription)")
            #endif
        }
    }
}

extension Notification.Name {
    static let habitCreated = Notification.Name("habitCreated")
    static let habitUpdated = Notification.Name("habitUpdated")
    static let habitDeleted = Notification.Name("habitDeleted")
}


