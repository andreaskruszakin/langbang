import Foundation
import SwiftUI
import Combine
import Observation

// MARK: - ViewModel for HabitsView

@MainActor
@Observable
final class HabitsViewModel {
    
    // MARK: - Published State

    var selectedDate: Date = Date()
    var nowItems: [HabitInstance] = []
    var upcomingItems: [HabitInstance] = []
    var completedItems: [HabitInstance] = []
    var skippedItems: [HabitInstance] = []
    /// Consecutive-day streak (up to `selectedDate`) where the user has
    /// completed at least one habit. Drives the "DAY STREAK" flame overlay.
    var dayStreak: Int = 0
    /// Login streak: consecutive days the user opened the app.
    /// Used for the toolbar streak badge display.
    var loginStreak: Int = 0
    var isLoading: Bool = false
    var isStale: Bool = false
    var error: String?
    /// True when we've successfully loaded but found no habits for the user
    var hasNoHabits: Bool = false
    private(set) var orderedListItems: [HabitInstance] = []
    private(set) var orderedActiveItemsCache: [HabitInstance] = []
    private(set) var mainRowSectionsCache = HabitsViewModel.HabitsMainRowSections(activeRows: [], completedRows: [])
    private(set) var visionColorHexById: [UUID: String] = [:]

    // MARK: - Derived State

    var listItems: [HabitInstance] {
        orderedListItems
    }

    /// Active (not completed/skipped) items ordered by the saved habit order.
    var orderedActiveItems: [HabitInstance] {
        orderedActiveItemsCache
    }

    /// Active items for the main view (excludes locally disabled habits).
    var mainActiveItems: [HabitInstance] {
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        return orderedActiveItems.filter { !isDisabled($0, dayKey: dayKey) }
    }

    /// Completed + skipped items in their existing order.
    var completedStackItems: [HabitInstance] {
        completedItems + skippedItems
    }

    /// Completed + skipped items for the main view (excludes locally disabled habits).
    var mainCompletedItems: [HabitInstance] {
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        return completedStackItems.filter { !isDisabled($0, dayKey: dayKey) }
    }

    /// Whether the main view needs a timer tick.
    var mainNeedsTimerTick: Bool {
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        let resolver = TimerStateResolver(shieldRepository: systemServices.shieldRepository)

        return mainActiveItems.contains { item in
            guard !item.completed, !item.skipped else { return false }
            switch item.type {
            case .track:
                return false
            case .timer, .schedule:
                let wasResetToday = systemServices.shieldRepository.wasResetToday(
                    habitId: item.id,
                    dayKey: dayKey
                )
                return resolver.resolve(
                    instance: item,
                    dayKey: dayKey,
                    wasResetToday: wasResetToday
                ).isActive
            }
        }
    }

    /// Resolves the occurrence date for an item, falling back to the selected date.
    func occurrenceDate(for item: HabitInstance) -> Date {
        let fallbackKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        return item.occurrenceDate(fallbackDayKey: fallbackKey) ?? selectedDate
    }

    private func isDisabled(_ item: HabitInstance, dayKey: String) -> Bool {
        data.disableState.isDisabled(habitId: item.id, dayKey: dayKey)
    }
    
    // MARK: - Ordering

    /// All unique habits for reorder sheet (deduplicated by ID)
    var habitOrderItems: [HabitOrderItem] {
        var seen = Set<UUID>()
        var result: [HabitOrderItem] = []
        
        for item in orderedListItems {
            if !seen.contains(item.id) {
                seen.insert(item.id)
                result.append(HabitOrderItem(id: item.id, emoji: item.emoji, title: item.name))
            }
        }
        return result
    }
    
    /// Saves the user-defined habit order
    func saveHabitOrder(_ ids: [UUID]) {
        data.orderStore.saveOrder(ids)
        // Trigger refresh to apply new order
        Task {
            await load(force: true)
        }
    }

    // MARK: - Services

    let habitFacade: HabitFacadeProtocol
    let systemServices: SystemServicesBundleProtocol
    let giftCardManager: GiftCardOfferManaging
    let subscriptionManager: SubscriptionManagerProtocol
    let eventsBus: HabitEventsBusType
    let dayKeyProvider: DayKeyProviderType
    let reloadScheduler: HabitReloadSchedulerType
    let reminderScheduler: ReminderScheduler
    let soundService: SoundServiceProtocol
    let analyticsService: AnalyticsServiceProtocol?
    
    // Store concrete type for @Bindable usage in SwiftUI
    internal let _progressStore: DayProgressStore
    var progressStore: any DayProgressStoreProtocol { _progressStore }
    
    internal let sessionProvider: any AuthSessionProviding
    
    // MARK: - Private State
    
    private var mutatingHabits: Set<UUID> = []
    private var cancellables = Set<AnyCancellable>()
    internal var mainRowSectionsDayKey: String?
    private var hasLoadedOnce = false
    private var currentlyLoadingKey: String?
    private var snapshotCache: [String: DaySnapshot] = [:]

    private static let snapshotKeyPrefix = "habits.daySnapshot."
    private static let snapshotUserIdKey = "habits.daySnapshot.lastUserId"
    private static let streakMilestones: Set<Int> = [3, 7, 14, 30, 60, 90, 180, 365]
    private let snapshotDefaults = UserDefaults.standard
    private let snapshotMaxAge: TimeInterval = 60 * 60 * 48

    // Convenience accessors mapping to the new facade structure
    internal var data: HabitDataFacade { habitFacade.data }
    internal var actions: HabitActionFacade { habitFacade.actions }
    internal var account: HabitAccountFacade { habitFacade.account }
    
    // Typed query service accessor
    internal var queryService: HabitQueryServiceProtocol { 
        data.query
    }

    // MARK: - Initialization

    @MainActor
    init(
        habitFacade: HabitFacadeProtocol,
        systemServices: SystemServicesBundleProtocol,
        giftCardManager: GiftCardOfferManaging,
        subscriptionManager: SubscriptionManagerProtocol,
        sessionProvider: any AuthSessionProviding,
        progressStore: (any DayProgressStoreProtocol)? = nil,
        soundService: SoundServiceProtocol,
        analyticsService: AnalyticsServiceProtocol? = nil,
        eventsBus: HabitEventsBusType = HabitEventsBus(),
        dayKeyProvider: DayKeyProviderType = DayKeyProvider(),
        reloadScheduler: HabitReloadSchedulerType = HabitReloadScheduler(),
        reminderScheduler: ReminderScheduler = LocalReminderScheduler()
    ) {
        self.habitFacade = habitFacade
        self.systemServices = systemServices
        self.giftCardManager = giftCardManager
        self.subscriptionManager = subscriptionManager
        self.sessionProvider = sessionProvider
        self._progressStore = (progressStore as? DayProgressStore) ?? DayProgressStore()
        self.soundService = soundService
        self.analyticsService = analyticsService

        self.eventsBus = eventsBus
        self.dayKeyProvider = dayKeyProvider
        self.reloadScheduler = reloadScheduler
        self.reminderScheduler = reminderScheduler

        // MARK: - Event Wiring

        // Refresh list when habits are created, updated, or deleted
        self.eventsBus.events
            .receive(on: DispatchQueue.main)
            .sink { [weak self] event in
                guard let self else { return }
                Task { @MainActor in
                    self.hasNoHabits = false
                    switch event {
                    case .updated(let habitId):
                        // Habit metadata was updated (name, emoji, schedule, etc.)
                        // Do NOT call applyOptimisticToggle - that's for completion toggling only!
                        // Instead, invalidate cache and reload to get fresh habit data
                        await self.queryService.clearCaches()
                        await self.load(force: true)
                        #if DEBUG
                        if let id = habitId {
                            print("📝 [HabitsVM] Habit \(id) updated - reloading data")
                        }
                        #endif
                    case .skipped(let habitId):
                        // Apply optimistic skip immediately for instant UI feedback
                        if let id = habitId {
                            self.applyOptimisticSkip(habitId: id)
                        }
                    case .undone(let habitId):
                        // Apply optimistic undo immediately - move from completed/skipped back to now
                        if let id = habitId {
                            self.applyOptimisticUndo(habitId: id)
                        }
                    case .started(let habitId):
                        // Started means habit was started (e.g., from detail view)
                        // Move from upcoming to now, but do NOT complete
                        if let id = habitId {
                            self.applyOptimisticStart(habitId: id)
                        }
                    case .progressUpdated(let habitId, let progress, let completed):
                        #if DEBUG
                        print("📩 [HabitsVM] Received progressUpdated: \(habitId), progress=\(progress)")
                        #endif
                        // Optimistic progress update - update in-place without flickering
                        self.applyOptimisticProgressUpdate(habitId: habitId, progress: progress, completed: completed)
                        // Only invalidate cache - don't trigger full reload to avoid flicker
                        // The optimistic update is already applied and server is already synced
                        // Skip enqueueMutationReload() - progress is already updated optimistically
                    case .created, .deleted:
                        // For create/delete, do a full reload
                        await self.queryService.clearCaches()
                        await self.load(force: true)
                    }
                }
            }
            .store(in: &cancellables)
        
        // MARK: - Notification Wiring

        // Listen for auto-completed habits (when app becomes active)
        NotificationCenter.default.publisher(for: .habitsAutoCompleted)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                #if DEBUG
                print("📩 [HabitsVM] Received habitsAutoCompleted - refreshing")
                #endif
                Task { @MainActor in
                    // Force reload to pick up auto-completed habits
                    await self.queryService.clearCaches()
                    await self.load(force: true)
                    await self.refreshDayStreak(asOf: self.selectedDate)
                }
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .visionUpdated)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                Task { @MainActor in
                    await self.refreshVisionColors()
                }
            }
            .store(in: &cancellables)
        
        #if DEBUG
        print("📦 [HabitsVM] init")
        #endif
    }

    // MARK: - View Lifecycle

    // MARK: - Cached State Updates

    func setOrderedCaches(listItems: [HabitInstance], activeItems: [HabitInstance]) {
        orderedListItems = listItems
        orderedActiveItemsCache = activeItems
    }

    func setMainRowSectionsCache(_ sections: HabitsViewModel.HabitsMainRowSections, dayKey: String) {
        mainRowSectionsCache = sections
        mainRowSectionsDayKey = dayKey
    }

    func onAppear() async {
        // 1) Show cached streak immediately (sync, non-blocking)
        if let cachedStreak = (sessionProvider as? any AuthStoreProtocol)?.userProfile?.stats.loginStreak {
            loginStreak = cachedStreak
        }

        _ = applyCachedSnapshotIfAvailable(for: selectedDate, allowOverride: false)

        if hasLoadedOnce {
            async let silentRefreshTask: Void = silentRefresh()
            async let flushTask: Void = flushPendingIfNeeded()
            async let dayStreakTask: Void = refreshDayStreak(asOf: selectedDate)
            async let loginStreakTask: Void = refreshLoginStreak()
            _ = await (silentRefreshTask, flushTask, dayStreakTask, loginStreakTask)
        } else {
            await load()
            async let flushTask: Void = flushPendingIfNeeded()
            async let dayStreakTask: Void = refreshDayStreak(asOf: selectedDate)
            async let loginStreakTask: Void = refreshLoginStreak()
            _ = await (flushTask, dayStreakTask, loginStreakTask)
        }
    }

    private func flushPendingIfNeeded() async {
        // Flushing is now handled by HabitSystemEngine during app maintenance
        // This method kept for future use if needed
    }
    
    /// ✅ Silent background refresh without showing loading state.
    /// Updates data if there are actual changes, otherwise keeps UI stable.
    private func silentRefresh() async {
        let key = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        
        #if DEBUG
        print("🔄 [HabitsVM] silentRefresh: Starting background fetch")
        #endif
        
        do {
            let (bundle, progress) = try await queryService.loadDayWithProgress(date: selectedDate)
            
            // Only update if still on the same day (user might have navigated away)
            guard dayKeyProvider.dayKey(for: selectedDate, timeZone: nil) == key else {
                #if DEBUG
                print("⏭️ [HabitsVM] silentRefresh: Day changed, skipping update")
                #endif
                return
            }
            
            await MainActor.run {
                // ✅ Only update if data actually changed (prevents unnecessary re-renders)
                let hasChanges = bundle.now.count != nowItems.count ||
                               bundle.completed.count != completedItems.count ||
                               bundle.upcoming.count != upcomingItems.count ||
                               bundle.skipped.count != skippedItems.count
                
                if hasChanges {
                    #if DEBUG
                    print("📊 [HabitsVM] silentRefresh: Changes detected, updating display")
                    #endif
                    apply(bundle: bundle, dayProgress: progress)
                } else {
                    #if DEBUG
                    print("✓ [HabitsVM] silentRefresh: No changes, keeping current display")
                    #endif
                }
                saveSnapshot(bundle: bundle, progress: progress, dayKey: key)
                let totalHabits = bundle.now.count + bundle.upcoming.count + bundle.completed.count + bundle.skipped.count
                hasNoHabits = totalHabits == 0
            }
        } catch {
            // Silent failure - don't surface errors for background refresh
            #if DEBUG
            print("⚠️ [HabitsVM] silentRefresh failed: \(error.localizedDescription)")
            #endif
        }
    }

    // MARK: - User Actions

    func onChangeDay(_ day: Date) {
        // Skip if same day selected
        let newKey = dayKeyProvider.dayKey(for: day, timeZone: nil)
        let oldKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        guard newKey != oldKey else { return }

        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            selectedDate = day
        }

        Task {
            let didApplyCache = applyCachedSnapshotIfAvailable(for: day, allowOverride: true)
            if !didApplyCache {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    nowItems = []
                    upcomingItems = []
                    completedItems = []
                    skippedItems = []
                }
                rebuildOrderedCaches()
                isLoading = true
            }

            await load(force: true)
            await refreshDayStreak(asOf: day)
            // Note: loginStreak doesn't need refresh on day change
            // since it's updated on app open, not day-specific navigation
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

    /// Keeps the dashboard anchored to today's date when the app returns
    /// from background after crossing midnight.
    func syncSelectedDateToTodayIfNeeded() {
        let today = Date()
        let todayKey = dayKeyProvider.dayKey(for: today, timeZone: nil)
        let selectedKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        guard selectedKey != todayKey else { return }
        onChangeDay(today)
    }

    // MARK: - Add Habit Gating

    enum AddHabitGate {
        case selection
        case paywall
    }

    enum ReflectionGate {
        case reflections
        case paywall
    }

    func addHabitGate() async -> AddHabitGate {
        let habitCount = await subscriptionManager.fetchHabitCount()
        return subscriptionManager.canCreateHabit(currentCount: habitCount) ? .selection : .paywall
    }

    func reflectionGate() -> ReflectionGate {
        subscriptionManager.isPremium ? .reflections : .paywall
    }

    // MARK: - Mutations

    func start(habitId: UUID, date: Date? = nil) {
        guard !mutatingHabits.contains(habitId) else { return }
        mutatingHabits.insert(habitId)

        let targetDate = date ?? selectedDate
        let shouldUpdateProgressStore = Calendar.current.isDate(targetDate, inSameDayAs: selectedDate)
        
        // Clear reset tracker when starting - ensures list won't reset habit back
        let dayKey = dayKeyProvider.dayKey(for: targetDate, timeZone: nil)
        systemServices.shieldRepository.clearReset(habitId: habitId, dayKey: dayKey)
        
        // Find the habit instance for blocking
        let habit = upcomingItems.first { $0.id == habitId }
            ?? nowItems.first { $0.id == habitId }
        
        // Optimistic: move from upcoming to now immediately
        applyOptimisticStart(habitId: habitId, updateProgressStore: shouldUpdateProgressStore)
        if let updated = nowItems.first(where: { $0.id == habitId }) {
            Task { await systemServices.liveActivityService.startOrUpdate(for: updated) }
        }
        Task {
            do {
                try await actions.occurrence.start(habitId: habitId, date: targetDate)
                // Start app blocking for timer/schedule habits with vision apps
                if let habit {
                    _ = await actions.blocking.startBlocking(instance: habit)
                }
                // Skip full reload - optimistic update already applied
            } catch {
                handleMutationError(error, context: "start")
                // Rollback: reload from server on error
                await load(force: true)
                await systemServices.liveActivityService.end(habitId: habitId)
            }
            mutatingHabits.remove(habitId)
        }
    }

    func complete(habitId: UUID, date: Date? = nil) {
        guard !mutatingHabits.contains(habitId) else { return }
        mutatingHabits.insert(habitId)

        let targetDate = date ?? selectedDate
        let targetDayKey = dayKeyProvider.dayKey(for: targetDate, timeZone: nil)
        let shouldUpdateProgressStore = Calendar.current.isDate(targetDate, inSameDayAs: selectedDate)
        let sourceHabit = (nowItems + upcomingItems + completedItems + skippedItems).first { $0.id == habitId }
        let previousDayStreak = dayStreak
        
        // Check if this is a past day - use direct complete (no intermediate "now" state)
        let isPastDay = !Calendar.current.isDateInToday(targetDate) &&
                        targetDate < Calendar.current.startOfDay(for: Date())
        
        // Optimistic: move directly to completed
        // For past days, always use applyOptimisticComplete to avoid intermediate active state
        if isPastDay {
            applyOptimisticComplete(habitId: habitId, updateProgressStore: shouldUpdateProgressStore)
        } else {
            applyOptimisticToggle(habitId: habitId, updateProgressStore: shouldUpdateProgressStore)
        }
        Task { await systemServices.liveActivityService.end(habitId: habitId) }
        
        Task {
            do {
                try await actions.occurrence.complete(habitId: habitId, date: targetDate)
                // Stop app blocking when habit completes
                actions.blocking.stopBlocking(habitId: habitId)
                // Skip enqueueMutationReload() - optimistic update is already applied
                // This prevents flickering when server data has different ordering
                await refreshDayStreak(asOf: targetDate)
                let completionProperties: [String: Any] = [
                    "habit_id": habitId.uuidString,
                    "habit_type": sourceHabit?.type.rawValue ?? "unknown",
                    "completion_day_key": targetDayKey,
                    "is_past_day_completion": isPastDay,
                    "day_streak": dayStreak
                ]
                analyticsService?.logEvent("habit_completed", parameters: completionProperties)

                if dayStreak > previousDayStreak {
                    analyticsService?.logEvent(
                        "habit_day_streak_updated",
                        parameters: [
                            "previous_streak": previousDayStreak,
                            "new_streak": dayStreak
                        ]
                    )
                    if Self.streakMilestones.contains(dayStreak) {
                        analyticsService?.logEvent(
                            "habit_day_streak_milestone_reached",
                            parameters: ["streak_count": dayStreak]
                        )
                    }
                }
                // Login streak is updated on app open, not habit completion
                
                // Track completion milestones for review prompt logic.
                #if DEBUG
                print("✅ [ReviewPrompt] HabitsViewModel complete success. Calling giftCardManager.onHabitCompleted() habitId=\(habitId)")
                #endif
                giftCardManager.onHabitCompleted()
            } catch {
                handleMutationError(error, context: "complete")
                // Roll back to server truth on failure
                await load(force: true)
            }
            mutatingHabits.remove(habitId)
        }
    }
    
    func skip(habitId: UUID, date: Date? = nil) {
        guard !mutatingHabits.contains(habitId) else { return }
        mutatingHabits.insert(habitId)
        let targetDate = date ?? selectedDate
        let shouldUpdateProgressStore = Calendar.current.isDate(targetDate, inSameDayAs: selectedDate)
        // Optimistic: move to skipped immediately
        applyOptimisticSkip(habitId: habitId, updateProgressStore: shouldUpdateProgressStore)
        // Stop app blocking when habit is skipped
        actions.blocking.stopBlocking(habitId: habitId)
        Task { await systemServices.liveActivityService.end(habitId: habitId) }
        // Note: Currently skipped habits are stored locally only (not synced to server)
        // The skip state will reset on reload. For persistence, a database column would be needed.
        _ = targetDate // placeholder to keep symmetry if we later persist skip by date
        mutatingHabits.remove(habitId)
    }
    
    /// Deletes a habit permanently from the backend.
    func deleteHabit(habitId: UUID) async throws {
        // 1. Optimistic delete - remove from local lists immediately for instant UI feedback
        applyOptimisticDelete(habitId: habitId)
        
        // 2. Delete from backend
        try await data.repository.deleteHabit(id: habitId)
        
        // 3. Cancel any local notifications for this habit
        await reminderScheduler.cancel(id: habitId)
        
        // 4. Clear query caches (including recurrence cache) so ensureOccurrences
        // doesn't try to create occurrences for the deleted habit
        await queryService.clearCaches()
        
        // 5. Notify other parts of the app
        NotificationCenter.default.post(name: .habitDeleted, object: habitId)
        
        // 6. Reload the list (will use fresh recurrence data without deleted habit)
        await load(force: true)
    }
    
    /// Optimistic delete - removes habit from local lists immediately
    private func applyOptimisticDelete(habitId: UUID) {
        nowItems.removeAll { $0.id == habitId }
        upcomingItems.removeAll { $0.id == habitId }
        completedItems.removeAll { $0.id == habitId }
        skippedItems.removeAll { $0.id == habitId }
        updateProgressStoreAfterOptimistic()
    }

    func updateTrackProgress(habitId: UUID, ratio: Double, date: Date? = nil) {
        guard !mutatingHabits.contains(habitId) else { return }
        mutatingHabits.insert(habitId)
        let targetDate = date ?? selectedDate
        Task {
            do {
                try await actions.occurrence.setTrackProgress(habitId: habitId, date: targetDate, ratio: ratio)
                // Skip full reload - progress is already updated optimistically via event bus
            } catch {
                handleMutationError(error, context: "track_progress")
            }
            mutatingHabits.remove(habitId)
        }
    }

    // MARK: - Error Handling

    private func handleMutationError(_ error: Error, context: String) {
        #if DEBUG
        print("❌ [HabitsVM] Mutation failed (\(context)): \(error)")
        #endif
        if let message = HabitsErrorMessage.mutation(error) {
            self.error = message
        }
    }

    // MARK: - Loading
    func load(force: Bool = false) async {
        let key = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        
        #if DEBUG
        print("📥 [HabitsVM] load(force: \(force)) starting for dayKey: \(key)")
        #endif

        // Deduplicate: skip if already loading this key
        if currentlyLoadingKey == key {
            #if DEBUG
            print("⏭️ [HabitsVM] load: Already loading \(key), skipping")
            #endif
            return
        }
        
        // At this point, we need to fetch from network
        currentlyLoadingKey = key

        async let visionGroupsTask: [VisionGroup]? = {
            try? await habitFacade.visionService.listMine()
        }()
        
        // Only show loading if we have no data to display
        let shouldShowLoading = nowItems.isEmpty && upcomingItems.isEmpty && completedItems.isEmpty && skippedItems.isEmpty
        if shouldShowLoading {
            isLoading = true
            #if DEBUG
            print("⏳ [HabitsVM] load: Showing loading state (no data to display)")
            #endif
        }
        error = nil

        do {
            let (bundle, progress) = try await queryService.loadDayWithProgress(date: selectedDate)
            if let visionGroups = await visionGroupsTask {
                visionColorHexById = buildVisionColorHexMap(from: visionGroups)
            }
            // Only apply if we're still on the same day (user might have switched)
            guard dayKeyProvider.dayKey(for: selectedDate, timeZone: nil) == key else {
                #if DEBUG
                print("⏭️ [HabitsVM] load: Day changed during fetch, discarding results")
                #endif
                currentlyLoadingKey = nil
                isLoading = false
                return
            }
            apply(bundle: bundle, dayProgress: progress)
            saveSnapshot(bundle: bundle, progress: progress, dayKey: key)
            isStale = false
            isLoading = false
            hasLoadedOnce = true

            // Track if user has no habits at all
            let totalHabits = bundle.now.count + bundle.upcoming.count + bundle.completed.count + bundle.skipped.count
            hasNoHabits = totalHabits == 0 && hasLoadedOnce
            
            #if DEBUG
            print("✅ [HabitsVM] load: Success - now=\(bundle.now.count) upcoming=\(bundle.upcoming.count) completed=\(bundle.completed.count)")
            #endif
        } catch {
            handleLoadError(error)
            isLoading = false
            isStale = true
            // Don't set hasNoHabits on error - we don't know if they have habits
        }
        currentlyLoadingKey = nil
    }

    private func handleLoadError(_ error: Error) {
        #if DEBUG
        print("❌ [HabitsViewModel] load error: \(error)")
        #endif
        if let message = HabitsErrorMessage.load(error) {
            self.error = message
        }
    }

    private func buildVisionColorHexMap(from groups: [VisionGroup]) -> [UUID: String] {
        var result: [UUID: String] = [:]
        for group in groups {
            guard let colorHex = group.colorHex, !colorHex.isEmpty else { continue }
            result[group.id] = colorHex
        }
        return result
    }

    func refreshVisionColors() async {
        do {
            let groups = try await habitFacade.visionService.listMine()
            visionColorHexById = buildVisionColorHexMap(from: groups)
        } catch {
            #if DEBUG
            print("⚠️ [HabitsVM] Failed to refresh vision colors: \(error)")
            #endif
        }
    }

    func fraction(for dayKey: String) -> Double {
        progressStore.fraction(for: dayKey)
    }

}

// MARK: - Day Snapshot Cache

private extension HabitsViewModel {
    struct DaySnapshot: Codable {
        let bundle: HabitDayBundle
        let progress: [DayProgress]
        let savedAt: Date
    }

    func applyCachedSnapshotIfAvailable(for day: Date, allowOverride: Bool) -> Bool {
        if !allowOverride {
            let hasData = !(nowItems.isEmpty && upcomingItems.isEmpty && completedItems.isEmpty && skippedItems.isEmpty)
            if hasData { return false }
        }
        let dayKey = dayKeyProvider.dayKey(for: day, timeZone: nil)
        guard let snapshot = loadSnapshot(for: dayKey) else { return false }
        apply(bundle: snapshot.bundle, dayProgress: snapshot.progress)
        isStale = true
        isLoading = false
        error = nil
        hasLoadedOnce = true
        let totalHabits = snapshot.bundle.now.count + snapshot.bundle.upcoming.count + snapshot.bundle.completed.count + snapshot.bundle.skipped.count
        hasNoHabits = totalHabits == 0
        return true
    }

    func snapshotUserKey() -> String {
        if let userKey = sessionProvider.getCurrentSession()?.userId.uuidString.lowercased() {
            snapshotDefaults.set(userKey, forKey: Self.snapshotUserIdKey)
            return userKey
        }
        if let lastUserKey = snapshotDefaults.string(forKey: Self.snapshotUserIdKey), !lastUserKey.isEmpty {
            return lastUserKey
        }
        return "anon"
    }

    func snapshotKey(for dayKey: String) -> String {
        let userKey = snapshotUserKey()
        return "\(Self.snapshotKeyPrefix)\(userKey).\(dayKey)"
    }

    func snapshotCandidateKeys(for dayKey: String) -> [String] {
        var keys: [String] = []
        let currentUserKey = sessionProvider.getCurrentSession()?.userId.uuidString.lowercased()
        if let currentUserKey, !currentUserKey.isEmpty {
            keys.append("\(Self.snapshotKeyPrefix)\(currentUserKey).\(dayKey)")
        }
        if let lastUserKey = snapshotDefaults.string(forKey: Self.snapshotUserIdKey),
           !lastUserKey.isEmpty,
           lastUserKey != currentUserKey {
            keys.append("\(Self.snapshotKeyPrefix)\(lastUserKey).\(dayKey)")
        }
        let anonKey = "\(Self.snapshotKeyPrefix)anon.\(dayKey)"
        if !keys.contains(anonKey) {
            keys.append(anonKey)
        }
        return keys
    }

    func loadSnapshot(for dayKey: String) -> DaySnapshot? {
        let primaryKey = snapshotKey(for: dayKey)
        for key in snapshotCandidateKeys(for: dayKey) {
            if let cached = snapshotCache[key] {
                if Date().timeIntervalSince(cached.savedAt) <= snapshotMaxAge {
                    if key != primaryKey {
                        snapshotCache[primaryKey] = cached
                    }
                    return cached
                }
                snapshotCache.removeValue(forKey: key)
            }
            guard let data = snapshotDefaults.data(forKey: key),
                  let snapshot = try? JSONDecoder().decode(DaySnapshot.self, from: data) else {
                continue
            }
            if Date().timeIntervalSince(snapshot.savedAt) > snapshotMaxAge {
                snapshotDefaults.removeObject(forKey: key)
                continue
            }
            snapshotCache[key] = snapshot
            if key != primaryKey {
                snapshotCache[primaryKey] = snapshot
                if let migrated = try? JSONEncoder().encode(snapshot) {
                    snapshotDefaults.set(migrated, forKey: primaryKey)
                }
            }
            return snapshot
        }
        return nil
    }

    func saveSnapshot(bundle: HabitDayBundle, progress: [DayProgress], dayKey: String) {
        let key = snapshotKey(for: dayKey)
        let snapshot = DaySnapshot(bundle: bundle, progress: progress, savedAt: Date())
        snapshotCache[key] = snapshot
        if let data = try? JSONEncoder().encode(snapshot) {
            snapshotDefaults.set(data, forKey: key)
        }
    }
}

extension Notification.Name {
    static let habitCreated = Notification.Name("habitCreated")
    static let habitUpdated = Notification.Name("habitUpdated")
    static let habitStarted = Notification.Name("habitStarted")
    static let habitSkipped = Notification.Name("habitSkipped")
    static let habitUndone = Notification.Name("habitUndone")
    static let habitProgressUpdated = Notification.Name("habitProgressUpdated")
    static let habitDeleted = Notification.Name("habitDeleted")
    static let habitsAutoCompleted = Notification.Name("habitsAutoCompleted")
    static let habitBreakStateChanged = Notification.Name("habitBreakStateChanged")
}

/// Payload for progress update notifications
struct HabitProgressUpdatePayloadNotification {
    let habitId: UUID
    let progress: HabitProgress
    let completed: Bool
}
