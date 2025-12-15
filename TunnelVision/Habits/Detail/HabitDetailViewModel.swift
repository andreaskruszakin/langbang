import Foundation
import SwiftUI

@MainActor
final class HabitDetailViewModel: ObservableObject {
    enum HabitKind { case schedule, timer, track }

    /// Snapshot of habit data for instant loading (passed from HabitsView)
    struct InitialData {
        let instance: HabitInstance?
        let title: String
        let emoji: String
        let progress: HabitProgress
        let completed: Bool
        let skipped: Bool
        let startAt: Date?
        let endAt: Date?
        let recurrenceDays: Set<Int>
        
        init(from instance: HabitInstance, recurrenceDays: Set<Int>? = nil) {
            self.instance = instance
            self.title = instance.name
            self.emoji = instance.emoji
            self.progress = instance.progress
            self.completed = instance.completed
            self.skipped = instance.skipped
            self.startAt = instance.startAt
            self.endAt = instance.endAt
            self.recurrenceDays = recurrenceDays ?? instance.recurrenceDays
        }
    }

    // Inputs
    let habitId: UUID
    let kind: HabitKind

    // Outputs
    @Published var title: String = ""
    @Published var emoji: String = ""
    @Published var countdownText: String = ""
    @Published var progressFraction: Double = 0
    @Published var windowStart: String = ""
    @Published var windowEnd: String = ""
    @Published var isActive: Bool = false
    @Published var isCompleted: Bool = false
    @Published var isSkipped: Bool = false
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var conflictBanner: String?
    @Published var recurrenceDays: Set<Int> = [] {
        didSet {
            // Recompute summary when recurrence changes
#if DEBUG
            print("🧭 [HabitDetailVM] recurrenceDays updated for \(habitId): \(recurrenceDays.sorted())")
#endif
            updateSummaryText()
        }
    }
    @Published var streakCount: Int = 0
    /// Summary line like "2/2 l · daily" for the header
    @Published var summaryText: String = ""

    // MARK: - Stats for new detail UI
    /// Momentum count (consecutive day streak)
    @Published var momentumCount: Int = 0
    /// Total completions count (all time)
    @Published var completionsCount: Int = 0
    
    /// Description text for the habit (from database)
    @Published var habitDescription: String = ""
    
    // MARK: - Break/Pause State
    /// Whether the habit is currently paused/on break
    @Published var isPaused: Bool = false {
        didSet { persistBreakState() }
    }
    /// When the break started (for calculating break duration)
    @Published var breakStartTime: Date? {
        didSet { persistBreakState() }
    }
    /// How long the user has been on break (updates every second)
    @Published var breakDuration: TimeInterval = 0
    
    /// Formatted break duration as MM:SS or HH:MM:SS
    var breakDurationText: String {
        let seconds = Int(breakDuration)
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        if h > 0 {
            return String(format: "%02d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
    
    // MARK: - Break State Persistence
    
    private var breakStateKey: String { "habitBreak_\(habitId.uuidString)" }
    
    private func persistBreakState() {
        let defaults = UserDefaults.standard
        if isPaused, let startTime = breakStartTime {
            defaults.set(startTime.timeIntervalSince1970, forKey: breakStateKey)
        } else {
            defaults.removeObject(forKey: breakStateKey)
        }
    }
    
    func restoreBreakState() {
        let defaults = UserDefaults.standard
        if let timestamp = defaults.object(forKey: breakStateKey) as? TimeInterval {
            let startTime = Date(timeIntervalSince1970: timestamp)
            // Only restore if the break started today (same day as habit date)
            let cal = Calendar.current
            if cal.isDate(startTime, inSameDayAs: date) {
                breakStartTime = startTime
                isPaused = true
                breakDuration = Date().timeIntervalSince(startTime)
            } else {
                // Break was from a different day, clear it
                defaults.removeObject(forKey: breakStateKey)
            }
        }
    }

    /// Whether the habit date is in the future (tomorrow or later)
    var isFutureDay: Bool {
        let cal = Date.tv_calendar
        return cal.compare(date, to: Date(), toGranularity: .day) == .orderedDescending
    }

    var loadTask: Task<Void, Never>?
    let date: Date
    let feedService: HabitsFeedService
    let dataService: HabitDetailDataServiceType
    let progressService: HabitDetailProgressServiceType
    let statsService: HabitStatsServiceType
    let ticker: HabitTickerType
    let dayKeyProvider: DayKeyProviderType
    let cacheService: HabitCacheServiceType?
    var currentInstance: HabitInstance?
    var scheduleFromTime: String?
    var scheduleToTime: String?
    var trackGoalUnitValue: String = HabitUnit.times.rawValue
    var trackGoalValue: Int = 0
    var hasLoadedOnce = false
    let initialData: InitialData?
    var shouldLoadMeta: Bool
    var shouldLoadRecurrence: Bool
    private var hasRequestedRecurrenceFallback = false
    private var hasAppliedCachedInstance = false
    var isMutating: Bool = false
    var lastSeenEtag: Date?

    init(
        habitId: UUID,
        kind: HabitKind,
        date: Date,
        initialData: InitialData? = nil,
        feedService: HabitsFeedService = SupabaseHabitsFeedService(),
        dataService: HabitDetailDataServiceType = SupabaseHabitDetailDataService(),
        progressService: HabitDetailProgressServiceType = SupabaseHabitDetailProgressService(),
        statsService: HabitStatsServiceType = HabitStatsService(queryService: SupabaseHabitQueryService()),
        ticker: HabitTickerType = HabitTicker(),
        dayKeyProvider: DayKeyProviderType = DayKeyProvider(),
        cacheService: HabitCacheServiceType? = HabitCacheService()
    ) {
        self.habitId = habitId
        self.kind = kind
        self.date = date
        self.initialData = initialData
        self.feedService = feedService
        self.dataService = dataService
        self.progressService = progressService
        self.statsService = statsService
        self.ticker = ticker
        self.dayKeyProvider = dayKeyProvider
        self.cacheService = cacheService
        self.shouldLoadMeta = initialData == nil
        self.shouldLoadRecurrence = true
        
        // Apply initial data immediately for instant display
        if let data = initialData {
            applyInitialData(data)
        }
        
        // If no initial data was supplied, try to hydrate from cache synchronously.
        if initialData == nil {
            applyCachedInstanceIfAvailable()
        }
    }
    
    /// Apply cached data immediately for instant UI
    private func applyInitialData(_ data: InitialData) {
        // Seed the live instance to avoid waiting for the async snapshot load.
        if let inst = data.instance {
            self.currentInstance = inst
            self.lastSeenEtag = inst.etag
        }
        self.title = data.title
        self.emoji = data.emoji
        self.isCompleted = data.completed
        self.isSkipped = data.skipped
        self.recurrenceDays = data.recurrenceDays
        self.currentInstance?.recurrenceDays = data.recurrenceDays
        self.lastSeenEtag = currentInstance?.etag
        
        // Set progress based on type (don't set summaryText here - wait for recurrence to load)
        switch kind {
        case .timer:
            if case .time(let total, let remaining) = data.progress {
                let elapsed = total - remaining
                self.progressFraction = total > 0 ? elapsed / total : 0
                
                // For timer: show start time → end time
                if let startAt = data.startAt {
                    let endAt = startAt.addingTimeInterval(total)
                    self.windowStart = Self.formatTime(startAt)
                    self.windowEnd = Self.formatTime(endAt)
                } else {
                    // Not started yet - show duration
                    self.windowStart = "0m"
                    self.windowEnd = Self.prettyDuration(seconds: total)
                }
                
                if data.completed {
                    self.countdownText = "00:00:00"
                    self.progressFraction = 1.0
                } else if remaining > 0 {
                    self.countdownText = Self.hms(Int(remaining))
                    self.isActive = data.startAt != nil
                } else {
                    self.countdownText = "Ready"
                }
            }
            
        case .track:
            if case .reps(let done, let total) = data.progress {
                self.progressFraction = total > 0 ? Double(done) / Double(total) : 0
                self.trackGoalValue = max(self.trackGoalValue, total)
                
                if total > 1 {
                    // Show progress if there's a real goal (total > 1)
                    self.windowStart = "\(done)"
                    self.windowEnd = "\(total)"
                    self.countdownText = data.completed ? "Completed" : "\(done) of \(total)"
                } else {
                    // No goal set - hide progress labels
                    self.windowStart = ""
                    self.windowEnd = ""
                    self.countdownText = data.completed ? "Completed" : "Today"
                }
                
                if data.completed {
                    self.progressFraction = 1.0
                } else {
                    self.isActive = done > 0
                }
            }
            
        case .schedule:
            if case .time(let total, let remaining) = data.progress {
                let elapsed = total - remaining
                self.progressFraction = total > 0 ? elapsed / total : 0
                
                // For schedule: show time range (will be updated from loadScheduleData)
                if let startAt = data.startAt, let endAt = data.endAt {
                    self.windowStart = Self.formatTime(startAt)
                    self.windowEnd = Self.formatTime(endAt)
                } else {
                    self.windowStart = Self.prettyDuration(seconds: elapsed)
                    self.windowEnd = Self.prettyDuration(seconds: total)
                }
                
                if data.completed {
                    self.countdownText = "00:00:00"
                    self.progressFraction = 1.0
                } else if remaining > 0 {
                    self.countdownText = Self.hms(Int(remaining))
                    self.isActive = data.startAt != nil
                } else {
                    self.countdownText = "Ready"
                }
            }
        }
    }
    
    /// Try to hydrate the view model from cached day data for instant load.
    private func applyCachedInstanceIfAvailable() {
        guard !hasAppliedCachedInstance, initialData == nil, let cacheService else { return }
        let dayKey = dayKeyProvider.dayKey(for: date, timeZone: nil)
        guard let entry = cacheService.load(dayKey: dayKey) else { return }
        let all = entry.bundle.now + entry.bundle.upcoming + entry.bundle.completed + entry.bundle.skipped
        guard let instance = all.first(where: { $0.id == habitId }) else { return }
        let snapshot = InitialData(from: instance)
        currentInstance = instance
        applyInitialData(snapshot)
        hasAppliedCachedInstance = true
        shouldLoadMeta = false
        if !instance.recurrenceDays.isEmpty {
            shouldLoadRecurrence = false
        }
        lastSeenEtag = instance.etag
        updateSummaryText()
        refreshProgressUI(now: Date())
    }
    
    /// Formats a Date to HH:mm time string
    static func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
    
    /// Returns a human-readable frequency label based on recurrence days
    var frequencyLabel: String {
        RecurrenceLabelFormatter.label(for: recurrenceDays)
    }

    deinit {
        ticker.stop()
        loadTask?.cancel()
    }

    func onAppear() {
        applyCachedInstanceIfAvailable()
        
        // Restore break state if user was on break
        restoreBreakState()

        // Always start the ticker (it may have been stopped by onDisappear)
        startTicking()

        guard !hasLoadedOnce else { return }
        hasLoadedOnce = true
        
        // If we have initial data, don't show loading - just refresh in background
        if initialData != nil || hasAppliedCachedInstance {
            refreshInBackground()
        } else {
            refreshAll()
        }
        
        // Load stats for the detail UI
        Task {
            await refreshStreakCount()
            await refreshHabitStats()
        }
    }

    func onDisappear() {
        ticker.stop()
        loadTask?.cancel()
    }
    
    /// Refresh data in background without showing loading indicator (used when we have cached data)
    private func refreshInBackground() {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            await self.loadDetailData()
            await self.loadProgressSnapshot()
            self.updateSummaryText()
                self.refreshProgressUI(now: Date())
        }
    }

    func refreshAll() {
        // Cancel any existing load task
        loadTask?.cancel()

        loadTask = Task { [weak self] in
            guard let self else { return }

            // Only show loading if we don't have initial data
            if self.initialData == nil && !self.hasAppliedCachedInstance {
                self.isLoading = true
            }

            await self.loadDetailData()
            await self.loadProgressSnapshot()
            self.updateSummaryText()
            self.refreshProgressUI(now: Date())
            self.isLoading = false
        }
    }

    private func startTicking() {
        ticker.start(interval: .seconds(1)) { [weak self] in
            guard let self else { return }
            self.updateCountdown(now: Date())
            self.updateBreakDuration()
        }
    }

    // MARK: - Loads

    private func loadDetailData() async {
        do {
            async let metaTask = shouldLoadMeta ? dataService.loadMeta(habitId: habitId) : nil
            async let scheduleTask = dataService.loadSchedule(habitId: habitId)
            async let trackTask = dataService.loadTrackGoal(habitId: habitId)
            async let recurrenceTask = shouldLoadRecurrence ? dataService.loadRecurrenceDays(habitId: habitId) : nil

            let meta = try await metaTask
            let schedule = try await scheduleTask
            let trackGoal = try await trackTask
            let recurrence = try await recurrenceTask

            if let meta {
                self.title = meta.title
                self.emoji = meta.emoji
                shouldLoadMeta = false
            }
            if let recurrence {
                self.recurrenceDays = recurrence
                shouldLoadRecurrence = false
                hasRequestedRecurrenceFallback = true
            }

            if let schedule = schedule {
                self.scheduleFromTime = schedule.from
                self.scheduleToTime = schedule.to
                self.windowStart = Self.hm(schedule.from)
                self.windowEnd = Self.hm(schedule.to)
            }

            if let trackGoal = trackGoal {
                self.trackGoalValue = trackGoal.value
                self.trackGoalUnitValue = trackGoal.unit
            }

            updateSummaryText()
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    // MARK: - Countdown / Progress

    func loadProgressSnapshot() async {
        do {
            if let instance = try await progressService.loadProgressSnapshot(habitId: habitId, date: date) {
                self.currentInstance = instance
                // Use ONLY the instance flags from the backend
                // Don't override based on which list it's in (that can be stale)
                self.isCompleted = instance.completed
                self.isSkipped = instance.skipped
                self.lastSeenEtag = instance.etag
                
                #if DEBUG
                print("📊 [HabitDetailVM] loadProgressSnapshot: completed=\(instance.completed), skipped=\(instance.skipped), progress=\(instance.progress)")
                #endif
                
                if instance.completed || instance.skipped {
                    self.progressFraction = 1.0
                    #if DEBUG
                    print("📊 [HabitDetailVM] Setting progressFraction=1.0 because completed=true")
                    #endif
                } else {
                    // Reset progress fraction based on actual progress data
                    switch instance.progress {
                    case .reps(let done, let total):
                        self.trackGoalValue = max(self.trackGoalValue, total)
                        self.progressFraction = total > 0 ? Double(done) / Double(total) : 0
                        self.windowStart = "\(done)"
                        self.windowEnd = "\(total)"
                        #if DEBUG
                        print("📊 [HabitDetailVM] Reps: done=\(done), total=\(total), progressFraction=\(self.progressFraction)")
                        #endif
                    case .time(let total, let remaining):
                        let elapsed = total - remaining
                        self.progressFraction = total > 0 ? elapsed / total : 0
                        #if DEBUG
                        print("📊 [HabitDetailVM] Time: total=\(total), remaining=\(remaining), elapsed=\(elapsed), progressFraction=\(self.progressFraction)")
                        #endif
                    }
                    self.refreshProgressUI(now: Date())
                }
            }
            // If recurrence still missing, trigger a one-time fallback fetch
            if recurrenceDays.isEmpty && !hasRequestedRecurrenceFallback {
                hasRequestedRecurrenceFallback = true
                Task { [weak self] in
                    guard let self else { return }
                    if let rec = try? await dataService.loadRecurrenceDays(habitId: habitId) {
                        await MainActor.run {
                            self.recurrenceDays = rec
                        }
                    }
                }
            }
        } catch {
#if DEBUG
            print("❌ HabitDetailViewModel loadProgressSnapshot failed: \(error.localizedDescription)")
#endif
        }
    }

}


