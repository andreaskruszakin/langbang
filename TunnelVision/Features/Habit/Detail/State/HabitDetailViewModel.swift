import Foundation
import SwiftUI
import Observation

// MARK: - HabitDetailViewModel

/// Main view model for the habit detail screen
@MainActor
@Observable
final class HabitDetailViewModel {
    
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
    
    let feedService: HabitFeedRepository
    let dataService: HabitDetailDataServiceType
    let progressService: HabitDetailProgressServiceType
    let queryService: HabitQueryServiceType
    let habitDraftService: HabitDraftService
    let blockingService: HabitBlockingService
    let shieldRepository: ShieldRepository
    let persistedTimerRepository: PersistedTimerRepository
    let autoStartService: HabitScheduleAutoStartServiceType
    let giftCardManager: GiftCardOfferManaging
    let ticker: HabitTickerType
    let dayKeyProvider: DayKeyProviderType
    
    // MARK: - Published State
    
    var title: String = ""
    var emoji: String = ""
    var countdownText: String = ""
    var progressFraction: Double = 0
    var windowStart: String = ""
    var windowEnd: String = ""
    var isActive: Bool = false
    var isCompleted: Bool = false
    var isSkipped: Bool = false
    var isLoading: Bool = false
    var errorMessage: String?
    var conflictBanner: String?
    var streakCount: Int = 0
    var summaryText: String = ""
    var momentumCount: Int = 0
    var completionsCount: Int = 0
    var habitDescription: String = ""
    var currentInstance: HabitInstance?
    
    var recurrenceDays: Set<Int> = [] {
        didSet {
            #if DEBUG
            print("🧭 [HabitDetailVM] recurrenceDays updated for \(habitId): \(recurrenceDays.sorted())")
            #endif
            updateSummaryText()
        }
    }
    
    // MARK: - Break/Pause State
    
    var isPaused: Bool = false {
        didSet { persistBreakState() }
    }
    var breakStartTime: Date? {
        didSet { persistBreakState() }
    }
    var breakEndTime: Date? {
        didSet { persistBreakState() }
    }
    var breakDurationMinutes: Int = 5 {
        didSet { persistBreakState() }
    }
    var breakDuration: TimeInterval = 0
    
    /// Text showing remaining break time (countdown format)
    var breakDurationText: String {
        guard let endTime = breakEndTime else {
            // Fallback to elapsed time if no end time set
            let seconds = Int(breakDuration)
            let m = seconds / 60
            let s = seconds % 60
            return String(format: "%d:%02d", m, s)
        }
        
        let remaining = max(0, endTime.timeIntervalSince(Date()))
        let minutes = Int(remaining) / 60
        let seconds = Int(remaining) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    /// Progress fraction for break (0.0 = just started, 1.0 = break over)
    var breakProgress: Double {
        guard let startTime = breakStartTime, let endTime = breakEndTime else { return 0 }
        let total = endTime.timeIntervalSince(startTime)
        guard total > 0 else { return 1 }
        let elapsed = Date().timeIntervalSince(startTime)
        return min(1.0, elapsed / total)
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

    var isScheduleHabit: Bool {
        kind == .schedule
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
        feedService: HabitFeedRepository,
        dataService: HabitDetailDataServiceType,
        progressService: HabitDetailProgressServiceType,
        queryService: HabitQueryServiceType,
        habitDraftService: HabitDraftService,
        blockingService: HabitBlockingService,
        shieldRepository: ShieldRepository,
        persistedTimerRepository: PersistedTimerRepository,
        autoStartService: HabitScheduleAutoStartServiceType,
        giftCardManager: GiftCardOfferManaging,
        ticker: HabitTickerType = HabitTicker(),
        dayKeyProvider: DayKeyProviderType = DayKeyProvider()
    ) {
        self.habitId = habitId
        self.kind = kind
        self.date = date
        self.initialData = initialData
        self.feedService = feedService
        self.dataService = dataService
        self.progressService = progressService
        self.queryService = queryService
        self.habitDraftService = habitDraftService
        self.blockingService = blockingService
        self.shieldRepository = shieldRepository
        self.persistedTimerRepository = persistedTimerRepository
        self.autoStartService = autoStartService
        self.giftCardManager = giftCardManager
        self.ticker = ticker
        self.dayKeyProvider = dayKeyProvider
        self.shouldLoadMeta = initialData == nil
        self.shouldLoadRecurrence = true
        
        // Apply initial data immediately
        if let data = initialData {
            applyInitialData(data)
        }
        
    }
    
    deinit {
        Task { @MainActor [weak self] in
            guard let self else { return }
            ticker.stop()
            loadTask?.cancel()
        }
    }
    
    // MARK: - Lifecycle
    
    func onAppear() {
        restoreBreakState()
        startTicking()
        
        guard !hasLoadedOnce else { return }
        hasLoadedOnce = true
        
        if initialData != nil {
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
        date.toTimeString()
    }
}
