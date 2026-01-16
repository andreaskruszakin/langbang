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

    let queryService: SupabaseHabitQueryService
    let occurrenceService: OccurrenceServiceType
    let habitService: HabitService
    let cacheService: HabitCacheServiceType
    let realtimeService: HabitRealtimeServiceType
    let eventsBus: HabitEventsBusType
    let dayKeyProvider: DayKeyProviderType
    let reloadScheduler: HabitReloadSchedulerType
    let visionInsightsService = VisionInsightsService()
    @StateObject private var giftCardManager = GiftCardOfferManager.shared
    private let reminderScheduler: ReminderScheduler
    private var cancellables: Set<AnyCancellable> = []
    private var mutatingHabits: Set<UUID> = []
    var hasAnyHabits: Bool = false
    /// Tracks whether initial load has been triggered to prevent duplicate calls
    private var hasLoadedOnce: Bool = false
    /// Currently loading day key to deduplicate concurrent requests
    private var currentlyLoadingKey: String?
    /// ✅ Tracks if we have valid cached data displayed (prevents "Loading habits..." on repeat launches)
    /// Note: Internal setter to allow extension to update when invalidating cache
    var hasValidCache: Bool = false
    let progressStore = DayProgressStore()
    private let supabase = SupabaseManager.shared

    init(
        queryService: SupabaseHabitQueryService? = nil,
        occurrenceService: OccurrenceServiceType? = nil,
        habitService: HabitService? = nil,
        cacheService: HabitCacheServiceType? = nil,
        realtimeService: HabitRealtimeServiceType? = nil,
        eventsBus: HabitEventsBusType = HabitEventsBus(),
        dayKeyProvider: DayKeyProviderType = DayKeyProvider(),
        reloadScheduler: HabitReloadSchedulerType = HabitReloadScheduler(),
        reminderScheduler: ReminderScheduler = LocalReminderScheduler()
    ) {
        let supabase = SupabaseManager.shared
        let authStore = supabase.authStore
        
        self.queryService = queryService ?? SupabaseHabitQueryService.shared
        self.occurrenceService = occurrenceService ?? QueuedOccurrenceService(
            base: HabitOccurrenceMutationService(
                habitRepository: supabase.repositoryRegistry.habitRepository,
                edgeRepository: supabase.repositoryRegistry.edgeRepository,
                habitSummaryRepository: supabase.repositoryRegistry.habitSummaryRepository
            ),
            queue: .shared
        )
        self.habitService = habitService ?? HabitService(
            habitRepository: supabase.repositoryRegistry.habitRepository,
            visionRepository: supabase.repositoryRegistry.visionRepository,
            sessionProvider: authStore
        )
        self.cacheService = cacheService ?? HabitCacheService(
            disk: .shared,
            sessionProvider: authStore,
            getFallbackUserId: { AuthSessionManager.lastAuthenticatedUserId() }
        )
        self.realtimeService = realtimeService ?? HabitRealtimeService(manager: supabase)
        self.eventsBus = eventsBus
        self.dayKeyProvider = dayKeyProvider
        self.reloadScheduler = reloadScheduler
        self.reminderScheduler = reminderScheduler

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
                        self.invalidateCacheForCurrentDay()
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
                        self.invalidateCacheForCurrentDay()
                    case .undone(let habitId):
                        // Apply optimistic undo immediately - move from completed/skipped back to now
                        if let id = habitId {
                            self.applyOptimisticUndo(habitId: id)
                        }
                        self.invalidateCacheForCurrentDay()
                    case .started(let habitId):
                        // Started means habit was started (e.g., from detail view)
                        // Move from upcoming to now, but do NOT complete
                        if let id = habitId {
                            self.applyOptimisticStart(habitId: id)
                        }
                        self.invalidateCacheForCurrentDay()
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
                    self.invalidateCacheForCurrentDay()
                    await self.queryService.clearCaches()
                    await self.load(force: true)
                    await self.refreshDayStreak(asOf: self.selectedDate)
                }
            }
            .store(in: &cancellables)
        
        // ✅ Check if cache preload was successful
        hasValidCache = prefillFromCache()
        
        #if DEBUG
        print("📦 [HabitsVM] init: hasValidCache=\(hasValidCache), hasAnyHabits=\(hasAnyHabits)")
        #endif
    }
    
    /// ✅ Prefill from cache for instant display. Returns true if cache was loaded successfully.
    @discardableResult
    private func prefillFromCache() -> Bool {
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        if let cached = cacheService.load(dayKey: dayKey) {
            apply(bundle: cached.bundle, dayProgress: cached.progress)
            hasLoadedOnce = true
            hasAnyHabits = !(cached.bundle.now.isEmpty && cached.bundle.upcoming.isEmpty && cached.bundle.completed.isEmpty && cached.bundle.skipped.isEmpty)
            
            #if DEBUG
            print("✅ [HabitsVM] Cache preloaded: now=\(cached.bundle.now.count) upcoming=\(cached.bundle.upcoming.count) completed=\(cached.bundle.completed.count)")
            #endif
            
            return true // ✅ Cache loaded successfully
        }
        return false // ✅ No cache available
    }

    func onAppear() {
        // 1) Show cached streak immediately (sync, non-blocking)
        if let cachedStreak = supabase.authStore.userProfile?.stats.loginStreak {
            loginStreak = cachedStreak
        }
        
        Task {
            // 2) Load habits (priority - this is what user sees)
            if hasValidCache && hasAnyHabits {
                // We have cached data displayed - just setup realtime listening
                subscribeRealtime(for: selectedDate)
                
                #if DEBUG
                print("✅ [HabitsVM] onAppear: Using cached data")
                #endif
                
                // Silent background refresh (non-blocking)
                Task.detached(priority: .utility) { [weak self] in
                    await self?.silentRefresh()
                }
            } else {
                // No cache - do full load
                #if DEBUG
                print("⏳ [HabitsVM] onAppear: No valid cache, loading from network")
                #endif
                
                hasLoadedOnce = true
                await load()
            }
            
            // 3) Background tasks (non-blocking, lower priority)
            Task.detached(priority: .utility) { [weak self] in
                // Retroactively complete missed habits
                await ScheduleRetroactiveCompletionService.shared.completeMissedScheduleHabits()
                
                // Flush any pending offline operations
                if let queued = await self?.occurrenceService as? QueuedOccurrenceService {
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
                    
                    cacheService.save(dayKey: key, bundle: bundle, progress: progress)
                    apply(bundle: bundle, dayProgress: progress)
                } else {
                    #if DEBUG
                    print("✓ [HabitsVM] silentRefresh: No changes, keeping current display")
                    #endif
                }
            }
        } catch {
            // Silent failure - don't surface errors for background refresh
            #if DEBUG
            print("⚠️ [HabitsVM] silentRefresh failed: \(error.localizedDescription)")
            #endif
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
            hasValidCache = true // ✅ Mark cache as valid for new day
            hasAnyHabits = !(cached.bundle.now.isEmpty && cached.bundle.upcoming.isEmpty && cached.bundle.completed.isEmpty && cached.bundle.skipped.isEmpty)
            
            #if DEBUG
            print("✅ [HabitsVM] onChangeDay: Instant display from cache for \(newKey)")
            #endif
        } else {
            hasValidCache = false // ✅ No cache for this day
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
            // ✅ For day changes, we want to ensure fresh data
            // Reset hasValidCache so load() will fetch from network
            if hasValidCache {
                // Cache exists - do silent background refresh
                Task.detached(priority: .utility) { [weak self] in
                    await self?.silentRefresh()
                }
            } else {
                // No cache - do full load
                await load()
            }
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
                HabitBlockingService.shared.stopBlocking(for: habitId)
                // Skip enqueueMutationReload() - optimistic update is already applied
                // This prevents flickering when server data has different ordering
                invalidateCacheForCurrentDay()
                await refreshDayStreak(asOf: selectedDate)
                // Login streak is updated on app open, not habit completion
                
                // Trigger Early Member offer check on first habit completion
                GiftCardOfferManager.shared.onFirstHabitCompleted()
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
        // 1. Optimistic delete - remove from local lists immediately for instant UI feedback
        applyOptimisticDelete(habitId: habitId)
        
        // 2. Delete from backend
        try await habitService.deleteHabit(id: habitId)
        
        // 3. Cancel any local notifications for this habit
        await reminderScheduler.cancel(id: habitId)
        
        // 4. Remove from disk cache
        cacheService.removeHabit(habitId)
        
        // 5. Clear query caches (including recurrence cache) so ensureOccurrences
        // doesn't try to create occurrences for the deleted habit
        await queryService.clearCaches()
        
        // 6. Notify other parts of the app
        NotificationCenter.default.post(name: .habitDeleted, object: habitId)
        
        // 7. Reload the list (will use fresh recurrence data without deleted habit)
        await load(force: true)
    }
    
    /// Optimistic delete - removes habit from local lists immediately
    private func applyOptimisticDelete(habitId: UUID) {
        nowItems.removeAll { $0.id == habitId }
        upcomingItems.removeAll { $0.id == habitId }
        completedItems.removeAll { $0.id == habitId }
        skippedItems.removeAll { $0.id == habitId }
    }

    func updateTrackProgress(habitId: UUID, ratio: Double) {
        guard !mutatingHabits.contains(habitId) else { return }
        mutatingHabits.insert(habitId)
        Task {
            do {
                try await occurrenceService.setTrackProgress(habitId: habitId, date: selectedDate, ratio: ratio)
                // Skip full reload - progress is already updated optimistically via event bus
                invalidateCacheForCurrentDay()
            } catch {
                self.error = error.localizedDescription
            }
            mutatingHabits.remove(habitId)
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
        
        // ✅ If not forcing and we have valid cache, exit immediately
        // This prevents redundant network requests
        if !force && hasValidCache {
            #if DEBUG
            print("✓ [HabitsVM] load: Valid cache exists, skipping network fetch")
            #endif
            return
        }

        // ✅ Check cache one more time if this is a new day or forced refresh
        if !force, let cached = cacheService.load(dayKey: key) {
            #if DEBUG
            print("📂 [HabitsVM] load: Found cache for \(key)")
            #endif
            
            apply(bundle: cached.bundle, dayProgress: cached.progress)
            hasLoadedOnce = true
            hasAnyHabits = !(cached.bundle.now.isEmpty && cached.bundle.upcoming.isEmpty && cached.bundle.completed.isEmpty && cached.bundle.skipped.isEmpty)
            hasValidCache = true
            
            return // ✅ CRITICAL: EXIT here - don't continue to network fetch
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
            let (bundle, progress) = try await queryService.loadDayWithProgress(date: selectedDate)
            // Only apply if we're still on the same day (user might have switched)
            guard dayKeyProvider.dayKey(for: selectedDate, timeZone: nil) == key else {
                #if DEBUG
                print("⏭️ [HabitsVM] load: Day changed during fetch, discarding results")
                #endif
                currentlyLoadingKey = nil
                isLoading = false
                return
            }
            cacheService.save(dayKey: key, bundle: bundle, progress: progress)
            apply(bundle: bundle, dayProgress: progress)
            isLoading = false
            isStale = false
            hasLoadedOnce = true
            hasValidCache = true // ✅ Mark cache as valid

            // Track if user has no habits at all
            let totalHabits = bundle.now.count + bundle.upcoming.count + bundle.completed.count + bundle.skipped.count
            hasNoHabits = totalHabits == 0 && hasLoadedOnce
            
            #if DEBUG
            print("✅ [HabitsVM] load: Success - now=\(bundle.now.count) upcoming=\(bundle.upcoming.count) completed=\(bundle.completed.count)")
            #endif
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
    static let habitStarted = Notification.Name("habitStarted")
    static let habitSkipped = Notification.Name("habitSkipped")
    static let habitUndone = Notification.Name("habitUndone")
    static let habitProgressUpdated = Notification.Name("habitProgressUpdated")
    static let habitDeleted = Notification.Name("habitDeleted")
    static let habitsAutoCompleted = Notification.Name("habitsAutoCompleted")
}

/// Payload for progress update notifications
struct HabitProgressUpdatePayloadNotification {
    let habitId: UUID
    let progress: HabitProgress
    let completed: Bool
}

