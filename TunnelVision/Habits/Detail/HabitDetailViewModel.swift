import Foundation
import SwiftUI

// MARK: - HabitDetailViewModel

/// Main view model for the habit detail screen
@MainActor
final class HabitDetailViewModel: ObservableObject {
    
    // MARK: - Types
    
    enum HabitKind { case schedule, timer, track }
    
    /// Snapshot of habit data for instant loading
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
    
    // MARK: - Inputs
    
    let habitId: UUID
    let kind: HabitKind
    let date: Date
    let initialData: InitialData?
    
    // MARK: - Services
    
    let feedService: HabitsFeedService
    let dataService: HabitDetailDataServiceType
    let progressService: HabitDetailProgressServiceType
    let statsService: HabitStatsServiceType
    let ticker: HabitTickerType
    let dayKeyProvider: DayKeyProviderType
    let cacheService: HabitCacheServiceType?
    
    // MARK: - Published State
    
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
    @Published var streakCount: Int = 0
    @Published var summaryText: String = ""
    @Published var momentumCount: Int = 0
    @Published var completionsCount: Int = 0
    @Published var habitDescription: String = ""
    @Published var currentInstance: HabitInstance?
    
    @Published var recurrenceDays: Set<Int> = [] {
        didSet {
            #if DEBUG
            print("🧭 [HabitDetailVM] recurrenceDays updated for \(habitId): \(recurrenceDays.sorted())")
            #endif
            updateSummaryText()
        }
    }
    
    // MARK: - Break/Pause State
    
    @Published var isPaused: Bool = false {
        didSet { persistBreakState() }
    }
    @Published var breakStartTime: Date? {
        didSet { persistBreakState() }
    }
    @Published var breakDuration: TimeInterval = 0
    
    var breakDurationText: String {
        let seconds = Int(breakDuration)
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return h > 0 ? String(format: "%02d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }
    
    // MARK: - Internal State
    
    var loadTask: Task<Void, Never>?
    var scheduleFromTime: String?
    var scheduleToTime: String?
    var trackGoalUnitValue: String = HabitUnit.times.rawValue
    var trackGoalValue: Int = 0
    var hasLoadedOnce = false
    var shouldLoadMeta: Bool
    var shouldLoadRecurrence: Bool
    var hasRequestedRecurrenceFallback = false
    var hasAppliedCachedInstance = false
    var isMutating: Bool = false
    var lastSeenEtag: Date?
    
    // MARK: - Computed Properties
    
    var isFutureDay: Bool {
        Date.tv_calendar.compare(date, to: Date(), toGranularity: .day) == .orderedDescending
    }
    
    var isPastDay: Bool {
        if isActiveCarryover { return false }
        return Date.tv_calendar.compare(date, to: Date(), toGranularity: .day) == .orderedAscending
    }
    
    /// True if this is a past day's habit that was not completed (review state)
    var isPastUncompleted: Bool {
        isPastDay && !isCompleted && !isSkipped
    }
    
    var frequencyLabel: String {
        RecurrenceLabelFormatter.label(for: recurrenceDays)
    }

    private var isActiveCarryover: Bool {
        guard kind == .schedule || kind == .timer else { return false }
        let instance = currentInstance ?? initialData?.instance
        guard let instance, instance.hasBeenStarted else { return false }
        let now = Date()
        switch kind {
        case .schedule:
            if let endAt = instance.endAt { return endAt > now }
            if let startAt = instance.startAt, case .time(let total, _) = instance.progress {
                return startAt.addingTimeInterval(total) > now
            }
            return false
        case .timer:
            guard let startAt = instance.startAt else { return false }
            if case .time(let total, _) = instance.progress {
                return startAt.addingTimeInterval(total) > now
            }
            return false
        case .track:
            return false
        }
    }
    
    // MARK: - Init
    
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
        
        // Load stats from cache synchronously
        if let cached = HabitStatsCache.shared.load(habitId: habitId) {
            self.momentumCount = cached.momentum
            self.completionsCount = cached.completions
        }
        
        // Apply initial data immediately
        if let data = initialData {
            applyInitialData(data)
        }
        
        // Try cache hydration
        if initialData == nil {
            applyCachedInstanceIfAvailable()
        }
    }
    
    deinit {
        ticker.stop()
        loadTask?.cancel()
    }
    
    // MARK: - Lifecycle
    
    func onAppear() {
        applyCachedInstanceIfAvailable()
        restoreBreakState()
        startTicking()
        
        guard !hasLoadedOnce else { return }
        hasLoadedOnce = true
        
        if initialData != nil || hasAppliedCachedInstance {
            refreshInBackground()
        } else {
            refreshAll()
        }
        
        Task {
            await refreshStreakCount()
            await refreshHabitStats()
        }
    }
    
    func onDisappear() {
        ticker.stop()
        loadTask?.cancel()
    }
    
    // MARK: - Ticker
    
    private func startTicking() {
        ticker.start(interval: .seconds(1)) { [weak self] in
            guard let self else { return }
            self.updateCountdown(now: Date())
            self.updateBreakDuration()
        }
    }
    
    // MARK: - Static Formatters
    
    static func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}
