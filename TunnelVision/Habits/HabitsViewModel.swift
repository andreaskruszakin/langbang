import Foundation
import SwiftUI
import Supabase
import Combine

// MARK: - ViewModel for HabitsView

@MainActor
final class HabitsViewModel: ObservableObject {
    
    @Published var selectedDate: Date = Date()
    @Published var nowItems: [HabitInstance] = []
    @Published var upcomingItems: [HabitInstance] = []
    @Published var completedItems: [HabitInstance] = []
    @Published var skippedItems: [HabitInstance] = []
    /// Consecutive-day streak (up to `selectedDate`) where the user has
    /// completed at least one habit. Drives the "DAY STREAK" flame overlay.
    @Published var dayStreak: Int = 0
    /// Login streak: consecutive days the user opened the app.
    /// Used for the toolbar streak badge display.
    @Published var loginStreak: Int = 0
    @Published var isLoading: Bool = false
    @Published var isStale: Bool = false
    @Published var error: String?
    /// True when we've successfully loaded but found no habits for the user
    @Published var hasNoHabits: Bool = false
    @Published var visionInsights: [VisionInsightsService.Insight] = []

    let queryService: HabitQueryServiceType
    let occurrenceService: OccurrenceServiceType
    let commandService: HabitCommandServiceType
    let cacheService: HabitCacheServiceType
    let realtimeService: HabitRealtimeServiceType
    let eventsBus: HabitEventsBusType
    let dayKeyProvider: DayKeyProviderType
    let reloadScheduler: HabitReloadSchedulerType
    let statsService: HabitStatsServiceType
    let visionInsightsService = VisionInsightsService()
    private let reminderScheduler: ReminderScheduler
    private var cancellables: Set<AnyCancellable> = []
    private var mutatingHabits: Set<UUID> = []
    var hasAnyHabits: Bool = false
    /// Tracks whether initial load has been triggered to prevent duplicate calls
    private var hasLoadedOnce: Bool = false
    /// Currently loading day key to deduplicate concurrent requests
    private var currentlyLoadingKey: String?
    let progressStore = DayProgressStore()

    init(
        queryService: HabitQueryServiceType = SupabaseHabitQueryService(),
        occurrenceService: OccurrenceServiceType = QueuedOccurrenceService(),
        commandService: HabitCommandServiceType = SupabaseHabitCommandService(),
        cacheService: HabitCacheServiceType = HabitCacheService(),
        realtimeService: HabitRealtimeServiceType = HabitRealtimeService(),
        eventsBus: HabitEventsBusType = HabitEventsBus(),
        dayKeyProvider: DayKeyProviderType = DayKeyProvider(),
        reloadScheduler: HabitReloadSchedulerType = HabitReloadScheduler(),
        statsService: HabitStatsServiceType? = nil,
        reminderScheduler: ReminderScheduler = LocalReminderScheduler()
    ) {
        self.queryService = queryService
        self.occurrenceService = occurrenceService
        self.commandService = commandService
        self.cacheService = cacheService
        self.realtimeService = realtimeService
        self.eventsBus = eventsBus
        self.dayKeyProvider = dayKeyProvider
        self.reloadScheduler = reloadScheduler
        self.statsService = statsService ?? HabitStatsService(queryService: queryService)
        self.reminderScheduler = reminderScheduler

        // Refresh list when habits are created, updated, or deleted
        eventsBus.events
            .receive(on: DispatchQueue.main)
            .sink { [weak self] event in
                guard let self else { return }
                Task { @MainActor in
                    self.hasNoHabits = false
                    switch event {
                    case .updated(let habitId):
                        // Apply instant optimistic update - move habit between lists
                        if let id = habitId {
                            self.applyOptimisticToggle(habitId: id)
                        }
                        // Background sync (debounced via realtime or mutation reload)
                        self.invalidateCacheForCurrentDay()
                        self.enqueueMutationReload()
                    case .progressUpdated(let habitId, let progress, let completed):
                        #if DEBUG
                        print("📩 [HabitsVM] Received progressUpdated: \(habitId), progress=\(progress)")
                        #endif
                        // Optimistic progress update - update in-place without flickering
                        self.applyOptimisticProgressUpdate(habitId: habitId, progress: progress, completed: completed)
                        // Only invalidate cache - don't trigger full reload to avoid flicker
                        // The optimistic update is already applied and server is already synced
                        self.invalidateCacheForCurrentDay()
                        // Skip enqueueMutationReload() - progress is already updated optimistically
                    case .created, .deleted:
                        // For create/delete, do a full reload
                        self.invalidateCacheForCurrentDay()
                        await self.queryService.clearCaches()
                        await self.load(force: true)
                    }
                    }
                }
                .store(in: &cancellables)
        
        prefillFromCache()
    }
    
    /// Prefill from cache for instant display.
    private func prefillFromCache() {
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        if let cached = cacheService.load(dayKey: dayKey) {
            apply(bundle: cached.bundle, dayProgress: cached.progress)
            hasLoadedOnce = true
            hasAnyHabits = !(cached.bundle.now.isEmpty && cached.bundle.upcoming.isEmpty && cached.bundle.completed.isEmpty && cached.bundle.skipped.isEmpty)
        }
    }

    func onAppear() {
        // Always attempt to load on appear - this ensures habits show even if
        // initial load failed or user has newly created habits
        Task {
            // Retroactively complete any past schedule habits that ended while app was closed
            await ScheduleRetroactiveCompletionService.shared.completeMissedScheduleHabits()
            
            if let queued = occurrenceService as? QueuedOccurrenceService {
                await queued.flushPending()
            }
            // If we've loaded before and have habits, just refresh realtime
            if hasLoadedOnce && hasAnyHabits {
                    subscribeRealtime(for: selectedDate)
                // Still do a background refresh to catch any new habits
                await load()
            } else {
                // First load or previous load returned empty - always try
                hasLoadedOnce = true
                await load()
            }
            await refreshDayStreak(asOf: selectedDate)
            await refreshLoginStreak()
        }
    }

    func onChangeDay(_ day: Date) {
        // Skip if same day selected
        let newKey = dayKeyProvider.dayKey(for: day, timeZone: nil)
        let oldKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        guard newKey != oldKey else { return }

        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            selectedDate = day
        }

        // Instant UI: show cached bundle for the target day, or clear lists to avoid stale rows.
        if let cached = cacheService.load(dayKey: newKey) {
            apply(bundle: cached.bundle, dayProgress: cached.progress)
            isLoading = false
            isStale = false
            hasLoadedOnce = true
            hasAnyHabits = !(cached.bundle.now.isEmpty && cached.bundle.upcoming.isEmpty && cached.bundle.completed.isEmpty && cached.bundle.skipped.isEmpty)
        } else {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                nowItems = []
                upcomingItems = []
                completedItems = []
                skippedItems = []
            }
            isLoading = true
        }

        subscribeRealtime(for: day)
        Task {
            await load()
            await refreshDayStreak(asOf: day)
            // Note: loginStreak doesn't need refresh on day change
            // since it's updated on app open, not day-specific navigation
            await prefetchAdjacentDays(center: day)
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
            await self.realtimeService.stop(reason: reason)
        }
    }

    deinit {
        let service = realtimeService
        Task { await service.stop(reason: "deinit") }
    }

    func start(habitId: UUID) {
        guard !mutatingHabits.contains(habitId) else { return }
        mutatingHabits.insert(habitId)
        
        // Find the habit instance for blocking
        let habit = upcomingItems.first { $0.id == habitId }
            ?? nowItems.first { $0.id == habitId }
        
        // Optimistic: move from upcoming to now immediately
        applyOptimisticStart(habitId: habitId)
        Task {
            do {
                try await occurrenceService.start(habitId: habitId, date: selectedDate)
                // Start app blocking for timer/schedule habits with vision apps
                if let habit {
                    await HabitBlockingService.shared.startBlockingIfNeeded(for: habit)
                }
                // Skip full reload - optimistic update already applied
                invalidateCacheForCurrentDay()
            } catch {
                self.error = error.localizedDescription
                // Rollback: reload from server on error
                await load(force: true)
            }
            mutatingHabits.remove(habitId)
        }
    }

    func complete(habitId: UUID) {
        guard !mutatingHabits.contains(habitId) else { return }
        mutatingHabits.insert(habitId)
        // Optimistic: move now -> completed immediately
        applyOptimisticToggle(habitId: habitId)
        Task {
            do {
                try await occurrenceService.complete(habitId: habitId, date: selectedDate)
                // Stop app blocking when habit completes
                HabitBlockingService.shared.stopBlocking(for: habitId)
                enqueueMutationReload()
                await refreshDayStreak(asOf: selectedDate)
                // Login streak is updated on app open, not habit completion
            } catch {
                self.error = error.localizedDescription
                // Roll back to server truth on failure
                await load(force: true)
            }
            mutatingHabits.remove(habitId)
        }
    }
    
    func skip(habitId: UUID) {
        guard !mutatingHabits.contains(habitId) else { return }
        mutatingHabits.insert(habitId)
        // Optimistic: move to skipped immediately
        applyOptimisticSkip(habitId: habitId)
        // Stop app blocking when habit is skipped
        HabitBlockingService.shared.stopBlocking(for: habitId)
        // Note: Currently skipped habits are stored locally only (not synced to server)
        // The skip state will reset on reload. For persistence, a database column would be needed.
        mutatingHabits.remove(habitId)
    }
    
    /// Deletes a habit permanently from the backend.
    func deleteHabit(habitId: UUID) async throws {
        try await commandService.deleteHabit(id: habitId)
        // Cancel any local notifications for this habit
        await reminderScheduler.cancel(id: habitId)
        // Remove from caches immediately
        cacheService.removeHabit(habitId)
        // Notify other parts of the app
        NotificationCenter.default.post(name: .habitDeleted, object: habitId)
        // Reload the list
        await load(force: true)
    }

    func updateTrackProgress(habitId: UUID, ratio: Double) {
        guard !mutatingHabits.contains(habitId) else { return }
        mutatingHabits.insert(habitId)
        Task {
            do {
                try await occurrenceService.setTrackProgress(habitId: habitId, date: selectedDate, ratio: ratio)
                enqueueMutationReload()
            } catch {
                self.error = error.localizedDescription
            }
            mutatingHabits.remove(habitId)
        }
    }

    // MARK: - Loading
    func load(force: Bool = false) async {
        let key = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)

        // Deduplicate: skip if already loading this key
        if currentlyLoadingKey == key { return }

        if !force, let cached = cacheService.load(dayKey: key) {
            apply(bundle: cached.bundle, dayProgress: cached.progress)
            hasLoadedOnce = true
            hasAnyHabits = !(cached.bundle.now.isEmpty && cached.bundle.upcoming.isEmpty && cached.bundle.completed.isEmpty && cached.bundle.skipped.isEmpty)
                // Continue to fetch fresh data in background
        }

        currentlyLoadingKey = key
        // Only show loading if we have no data to display
        let shouldShowLoading = nowItems.isEmpty && upcomingItems.isEmpty && completedItems.isEmpty && skippedItems.isEmpty
        if shouldShowLoading {
            isLoading = true
        }
        error = nil

        do {
            let (bundle, progress) = try await queryService.loadDayWithProgress(date: selectedDate)
            // Only apply if we're still on the same day (user might have switched)
            guard dayKeyProvider.dayKey(for: selectedDate, timeZone: nil) == key else {
                currentlyLoadingKey = nil
                isLoading = false
                return
            }
            cacheService.save(dayKey: key, bundle: bundle, progress: progress)
            apply(bundle: bundle, dayProgress: progress)
            isLoading = false
            isStale = false
            hasLoadedOnce = true

            // Track if user has no habits at all
            let totalHabits = bundle.now.count + bundle.upcoming.count + bundle.completed.count + bundle.skipped.count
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

    func fraction(for dayKey: String) -> Double {
        progressStore.fraction(for: dayKey)
    }

    /// Prefetch previous and next day bundles to warm cache and reduce flicker.
    private func prefetchAdjacentDays(center: Date) async {
        let cal = Date.tv_calendar
        let offsets = [-1, 1]
        for offset in offsets {
            guard let day = cal.date(byAdding: .day, value: offset, to: center) else { continue }
            let key = dayKeyProvider.dayKey(for: day, timeZone: nil)
            // Skip if already cached
            if cacheService.load(dayKey: key) != nil { continue }
        do {
                let (bundle, progress) = try await queryService.loadDayWithProgress(date: day)
                cacheService.save(dayKey: key, bundle: bundle, progress: progress)
        } catch {
                // Ignore prefetch failures to avoid surfacing noise in UI
            }
        }
    }
}

extension Notification.Name {
    static let habitCreated = Notification.Name("habitCreated")
    static let habitUpdated = Notification.Name("habitUpdated")
    static let habitProgressUpdated = Notification.Name("habitProgressUpdated")
    static let habitDeleted = Notification.Name("habitDeleted")
}

/// Payload for progress update notifications
struct HabitProgressUpdatePayload {
    let habitId: UUID
    let progress: HabitProgress
    let completed: Bool
}


