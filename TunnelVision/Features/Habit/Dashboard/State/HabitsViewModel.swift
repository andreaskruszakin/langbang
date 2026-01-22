import Foundation
import SwiftUI
import Combine

// MARK: - ViewModel for HabitsView

@MainActor
final class HabitsViewModel: ObservableObject {
    
    // MARK: - Published State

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
    @Published private(set) var orderedListItems: [HabitInstance] = []
    @Published private(set) var orderedActiveItemsCache: [HabitInstance] = []
    @Published private(set) var mainRowSectionsCache = HabitsViewModel.HabitsMainRowSections(activeRows: [], completedRows: [])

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
        mainActiveItems.contains { item in
            guard !item.completed, !item.skipped else { return false }
            guard item.hasBeenStarted else { return false }
            return item.type == .timer || item.type == .schedule
        }
    }

    private func isDisabled(_ item: HabitInstance, dayKey: String) -> Bool {
        HabitDisableStateStore.isDisabled(habitId: item.id, dayKey: dayKey)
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
        HabitOrderStore.shared.saveOrder(ids)
        // Trigger refresh to apply new order
        Task {
            await load(force: true)
        }
    }

    // MARK: - Dependencies

    let queryService: HabitQueryServiceType
    let occurrenceService: OccurrenceServiceType
    let habitMutationService: HabitMutationService
    let blockingService: HabitBlockingService
    let retroactiveCompletionService: RetroactiveCompletionService
    let loginStreakService: AuthLoginStreakService
    let eventsBus: HabitEventsBusType
    let dayKeyProvider: DayKeyProviderType
    let reloadScheduler: HabitReloadSchedulerType
    let visionInsightsService = VisionInsightsService()
    private let giftCardManager: GiftCardOfferManaging
    private let subscriptionManager: SubscriptionManager
    let habitRepository: HabitRepositoryProtocol
    private let reminderScheduler: ReminderScheduler
    private var cancellables: Set<AnyCancellable> = []
    private var mutatingHabits: Set<UUID> = []
    /// Tracks whether initial load has been triggered to prevent duplicate calls
    private var hasLoadedOnce: Bool = false
    /// Currently loading day key to deduplicate concurrent requests
    private var currentlyLoadingKey: String?
    var mainRowSectionsDayKey: String?
    let progressStore = DayProgressStore()
    internal let sessionProvider: AuthSessionProviding

    // MARK: - Initialization

    @MainActor
    init(
        services: HabitServices? = nil,
        dependencies: AppDependencies? = nil,
        habitRepository: HabitRepositoryProtocol? = nil,
        queryService: HabitQueryServiceType? = nil,
        occurrenceService: OccurrenceServiceType? = nil,
        habitMutationService: HabitMutationService? = nil,
        blockingService: HabitBlockingService? = nil,
        retroactiveCompletionService: RetroactiveCompletionService? = nil,
        loginStreakService: AuthLoginStreakService? = nil,
        giftCardManager: GiftCardOfferManaging? = nil,
        subscriptionManager: SubscriptionManager? = nil,
        eventsBus: HabitEventsBusType = HabitEventsBus(),
        dayKeyProvider: DayKeyProviderType = DayKeyProvider(),
        reloadScheduler: HabitReloadSchedulerType = HabitReloadScheduler(),
        reminderScheduler: ReminderScheduler = LocalReminderScheduler()
    ) {
        let resolved: HabitServices
        if let services {
            resolved = services
        } else {
            guard let dependencies else {
                preconditionFailure("HabitsViewModel requires dependencies when services are not provided.")
            }
            resolved = HabitServices.live(deps: dependencies)
        }
        guard let resolvedGiftCardManager = giftCardManager ?? dependencies?.giftCardOfferManager else {
            preconditionFailure("HabitsViewModel requires a giftCardManager when dependencies are not provided.")
        }
        guard let resolvedSubscriptionManager = subscriptionManager ?? dependencies?.subscriptionManager else {
            preconditionFailure("HabitsViewModel requires a subscriptionManager when dependencies are not provided.")
        }
        guard let resolvedHabitRepository = habitRepository ?? dependencies?.repositoryRegistry.habitRepository else {
            preconditionFailure("HabitsViewModel requires a habitRepository when dependencies are not provided.")
        }

        self.queryService = queryService ?? resolved.queryService
        self.occurrenceService = occurrenceService ?? resolved.occurrenceService
        self.habitMutationService = habitMutationService ?? resolved.habitMutationService
        self.blockingService = blockingService ?? resolved.blockingService
        self.retroactiveCompletionService = retroactiveCompletionService ?? resolved.retroactiveCompletionService
        self.loginStreakService = loginStreakService ?? resolved.loginStreakService
        self.giftCardManager = resolvedGiftCardManager
        self.subscriptionManager = resolvedSubscriptionManager
        self.sessionProvider = resolved.authStore
        self.habitRepository = resolvedHabitRepository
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
        
        #if DEBUG
        print("📦 [HabitsVM] init")
        #endif

        _ = prefillFromQueryCache()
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

    func onAppear() {
        // 1) Show cached streak immediately (sync, non-blocking)
        if let cachedStreak = (sessionProvider as? AuthStore)?.userProfile?.stats.loginStreak {
            loginStreak = cachedStreak
        }
        
        Task {
            // 2) Load habits (priority - this is what user sees)
            if hasLoadedOnce {
                Task.detached(priority: .utility) { [weak self] in
                    await self?.silentRefresh()
                }
            } else {
                await load()
            }
            
            // 3) Background tasks (non-blocking, lower priority)
            Task.detached(priority: .utility) { [weak self] in
                guard let self else { return }
                // Retroactively complete missed habits
                await self.retroactiveCompletionService.completeMissedScheduleHabits()
                
                // Flush any pending offline operations
                if let queued = await self.occurrenceService as? QueuedOccurrenceService {
                    await queued.flushPending()
                }
            }
            
            // 4) Update streaks in background (don't block UI)
            Task.detached(priority: .utility) { [weak self] in
                await self?.refreshDayStreak(asOf: self?.selectedDate ?? Date())
                await self?.refreshLoginStreak()
            }
        }
    }
    
    /// ✅ Silent background refresh without showing loading state.
    /// Updates data if there are actual changes, otherwise keeps UI stable.
    private func silentRefresh() async {
        let key = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        
        #if DEBUG
        print("🔄 [HabitsVM] silentRefresh: Starting background fetch")
        #endif
        
        do {
            let (bundle, progress) = try await queryService.loadDayWithProgress(date: selectedDate, forceRefresh: true)
            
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

        let cached = cachedDayBundle(for: day)
        if let cached {
            apply(bundle: cached.bundle, dayProgress: cached.progress)
            isLoading = false
        } else {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                nowItems = []
                upcomingItems = []
                completedItems = []
                skippedItems = []
            }
            rebuildOrderedCaches()
            isLoading = true
        }

        Task {
            await load(force: cached != nil)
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

    // MARK: - Add Habit Gating

    enum AddHabitGate {
        case selection
        case paywall
    }

    func addHabitGate() async -> AddHabitGate {
        let habitCount = await subscriptionManager.fetchHabitCount()
        return subscriptionManager.canCreateHabit(currentCount: habitCount) ? .selection : .paywall
    }

    // MARK: - Mutations

    func start(habitId: UUID) {
        guard !mutatingHabits.contains(habitId) else { return }
        mutatingHabits.insert(habitId)
        
        // Clear reset tracker when starting - ensures list won't reset habit back
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        HabitResetStateTracker.clearReset(habitId: habitId, dayKey: dayKey)
        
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
                    await blockingService.startBlockingIfNeeded(for: habit)
                }
                // Skip full reload - optimistic update already applied
            } catch {
                handleMutationError(error, context: "start")
                // Rollback: reload from server on error
                await load(force: true)
            }
            mutatingHabits.remove(habitId)
        }
    }

    func complete(habitId: UUID) {
        guard !mutatingHabits.contains(habitId) else { return }
        mutatingHabits.insert(habitId)
        
        // Check if this is a past day - use direct complete (no intermediate "now" state)
        let isPastDay = !Calendar.current.isDateInToday(selectedDate) &&
                        selectedDate < Calendar.current.startOfDay(for: Date())
        
        // Optimistic: move directly to completed
        // For past days, always use applyOptimisticComplete to avoid intermediate active state
        if isPastDay {
            applyOptimisticComplete(habitId: habitId)
        } else {
            applyOptimisticToggle(habitId: habitId)
        }
        
        Task {
            do {
                try await occurrenceService.complete(habitId: habitId, date: selectedDate)
                // Stop app blocking when habit completes
                blockingService.stopBlocking(for: habitId)
                // Skip enqueueMutationReload() - optimistic update is already applied
                // This prevents flickering when server data has different ordering
                await refreshDayStreak(asOf: selectedDate)
                // Login streak is updated on app open, not habit completion
                
                // Trigger Early Member offer check on first habit completion
                giftCardManager.onFirstHabitCompleted()
            } catch {
                handleMutationError(error, context: "complete")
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
        blockingService.stopBlocking(for: habitId)
        // Note: Currently skipped habits are stored locally only (not synced to server)
        // The skip state will reset on reload. For persistence, a database column would be needed.
        mutatingHabits.remove(habitId)
    }
    
    /// Deletes a habit permanently from the backend.
    func deleteHabit(habitId: UUID) async throws {
        // 1. Optimistic delete - remove from local lists immediately for instant UI feedback
        applyOptimisticDelete(habitId: habitId)
        
        // 2. Delete from backend
        try await habitMutationService.deleteHabit(id: habitId)
        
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

    func updateTrackProgress(habitId: UUID, ratio: Double) {
        guard !mutatingHabits.contains(habitId) else { return }
        mutatingHabits.insert(habitId)
        Task {
            do {
                try await occurrenceService.setTrackProgress(habitId: habitId, date: selectedDate, ratio: ratio)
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
            let (bundle, progress) = try await queryService.loadDayWithProgress(date: selectedDate, forceRefresh: force)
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

    @discardableResult
    private func prefillFromQueryCache() -> Bool {
        guard let cached = cachedDayBundle(for: selectedDate) else { return false }
        apply(bundle: cached.bundle, dayProgress: cached.progress)
        let totalHabits = cached.bundle.now.count + cached.bundle.upcoming.count + cached.bundle.completed.count + cached.bundle.skipped.count
        hasNoHabits = totalHabits == 0
        isLoading = false
        hasLoadedOnce = true
        return true
    }

    private func cachedDayBundle(for date: Date) -> (bundle: HabitDayBundle, progress: [DayProgress])? {
        guard let cacheProvider = queryService as? HabitQueryCacheProviding else { return nil }
        return cacheProvider.cachedDayWithProgress(date: date)
    }

    func fraction(for dayKey: String) -> Double {
        progressStore.fraction(for: dayKey)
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
