import Foundation
import SwiftUI
import Observation

struct HabitMomentumPresentationSeed: Equatable {
    let momentumCount: Int
    let tone: HabitMomentumDisplay.Tone
}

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
    
    let habitFacade: HabitFacadeProtocol
    let systemServices: SystemServicesBundleProtocol
    let insightAvailabilityProvider: AIModelAvailabilityProviding
    let insightGenerator: HabitInsightGenerating
    let insightsService: HabitInsightsServiceProtocol
    let momentumSeedStore: HabitMomentumSeedStoreProtocol
    let healthLinkRepository: HabitHealthLinkRepositoryProtocol
    let healthDataService: HabitHealthDataServiceProtocol
    let habitEventsBus: HabitEventsBusType
    private let subscriptionManager: SubscriptionManagerProtocol
    private let authStore: AuthStoreProtocol
    
    // Convenience accessors using refactored facade
    var feedService: HabitFeedRepositoryProtocol { habitFacade.data.feed }
    var dataService: HabitDetailDataServiceProtocol { 
        RemoteHabitDetailDataService(habitRepository: habitFacade.data.repository)
    }
    var progressService: HabitDetailProgressServiceProtocol { habitFacade.detailProgressService }
    var queryService: HabitQueryServiceProtocol { habitFacade.data.query }
    var sharedMomentumService: HabitSharedMomentumService {
        HabitSharedMomentumService(habitRepository: habitFacade.data.repository)
    }
    var habitDraftService: any HabitDraftServiceProtocol { habitFacade.account.draft }
    var blockingCoordinator: BlockingCoordinatorProtocol { habitFacade.actions.blocking }
    var shieldRepository: ShieldRepositoryProtocol { systemServices.shieldRepository }
    var persistedTimerRepository: PersistedTimerRepositoryProtocol { systemServices.persistedTimerRepository }
    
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
    var momentumAnimationStyle: HabitMomentumDisplay.AnimationStyle = .steady
    var momentumTone: HabitMomentumDisplay.Tone = .active
    var momentumPresentationSeed: HabitMomentumPresentationSeed?
    var hasResolvedMomentumPresentation: Bool = false
    var momentumCompletedDayKeys: Set<String> = []
    var momentumSkippedDayKeys: Set<String> = []
    var hasBuddyLinkState: Bool = false
    var healthLink: HabitHealthLink?
    var healthDailyComparableValue: Double?
    var habitDescription: String = ""
    var habitOwnerUserId: UUID?
    var currentInstance: HabitInstance?
    var visionColorHex: String?
    var insightsDisplay: HabitInsightsDisplay = .placeholder

    var insight: HabitInsight?
    var insightText: AttributedString?
    var insightAvailability: AIModelAvailability = .notSupported

    var lastInsightCompletionCount: Int = 0
    var insightTask: Task<Void, Never>?
    var sharedMomentumSnapshot: HabitSharedMomentumSnapshot?
    var buddyPollingTask: Task<Void, Never>?
    var statsLoadTask: Task<Void, Never>?
    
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
    private var lastVisionGroupId: UUID?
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

    var isPremium: Bool {
        subscriptionManager.isPremium
    }

    var memberSinceDate: Date {
        authStore.userProfile?.createdAt ?? Date()
    }

    private var isActiveCarryover: Bool {
        guard kind == .schedule || kind == .timer else { return false }
        let instance = currentInstance ?? initialData?.instance
        guard let instance, instance.hasBeenStarted else { return false }
        let now = Date()
        switch kind {
        case .schedule:
            if let startAt = instance.startAt, let rawEndAt = instance.endAt {
                var endAt = rawEndAt
                if endAt <= startAt {
                    endAt = endAt.addingTimeInterval(24 * 60 * 60)
                }
                return endAt > now
            }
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
        habitFacade: HabitFacadeProtocol,
        systemServices: SystemServicesBundleProtocol,
        giftCardManager: GiftCardOfferManaging,
        insightAvailabilityProvider: AIModelAvailabilityProviding,
        insightGenerator: HabitInsightGenerating,
        insightsService: HabitInsightsServiceProtocol,
        momentumSeedStore: HabitMomentumSeedStoreProtocol,
        healthLinkRepository: HabitHealthLinkRepositoryProtocol,
        healthDataService: HabitHealthDataServiceProtocol,
        subscriptionManager: SubscriptionManagerProtocol,
        authStore: AuthStoreProtocol,
        habitEventsBus: HabitEventsBusType = HabitEventsBus(),
        ticker: HabitTickerType = HabitTicker(),
        dayKeyProvider: DayKeyProviderType = DayKeyProvider()
    ) {
        self.habitId = habitId
        self.kind = kind
        self.date = date
        self.initialData = initialData
        self.habitFacade = habitFacade
        self.systemServices = systemServices
        self.giftCardManager = giftCardManager
        self.insightAvailabilityProvider = insightAvailabilityProvider
        self.insightGenerator = insightGenerator
        self.insightsService = insightsService
        self.momentumSeedStore = momentumSeedStore
        self.healthLinkRepository = healthLinkRepository
        self.healthDataService = healthDataService
        self.subscriptionManager = subscriptionManager
        self.authStore = authStore
        self.habitEventsBus = habitEventsBus
        self.ticker = ticker
        self.dayKeyProvider = dayKeyProvider
        self.shouldLoadMeta = initialData == nil
        self.shouldLoadRecurrence = true
        
        // Apply initial data immediately
        if let data = initialData {
            applyInitialData(data)
        }
        hydrateMomentumPresentationFromCacheIfAvailable()
        
    }
    
    /// Cancels directly, on the main actor. The old version hopped to a task with `[weak self]`,
    /// which is always nil by the time a deinit runs, so the ticker and the buddy polling kept
    /// going forever.
    isolated deinit {
        ticker.stop()
        loadTask?.cancel()
        insightTask?.cancel()
        buddyPollingTask?.cancel()
        statsLoadTask?.cancel()
    }
    
    // MARK: - Lifecycle
    
    func onAppear() {
        restoreBreakState()
        startTicking()
        hydrateMomentumPresentationFromCacheIfAvailable()
        hydrateMomentumPresentationFromLocalStateIfNeeded()
        hydrateBuddyProgressFromCacheIfAvailable()
        
        guard !hasLoadedOnce else { return }
        hasLoadedOnce = true
        
        if initialData != nil {
            refreshInBackground()
        } else {
            refreshAll()
        }
        
        statsLoadTask = Task { [weak self] in
            await self?.refreshStreakCount()
            await self?.refreshHabitStats()
            // Closing the sheet before the stats arrive must not start polling afterwards.
            guard !Task.isCancelled else { return }
            self?.startBuddyProgressPolling()
            await self?.refreshInsightCards()
        }
    }
    
    func onDisappear() {
        ticker.stop()
        loadTask?.cancel()
        statsLoadTask?.cancel()
        statsLoadTask = nil
        stopBuddyProgressPolling()
    }
    
    // MARK: - Ticker
    
    private func startTicking() {
        ticker.start(interval: .seconds(1)) { [weak self] in
            guard let self else { return }
            self.updateCountdown(now: Date())
            self.updateBreakDuration()
        }
    }

    // MARK: - Vision Color

    func refreshVisionColor(for visionGroupId: UUID?) {
        guard let visionGroupId else {
            visionColorHex = nil
            lastVisionGroupId = nil
            return
        }
        guard lastVisionGroupId != visionGroupId else { return }
        lastVisionGroupId = visionGroupId

        Task { [weak self] in
            guard let self else { return }
            let groups = try? await habitFacade.visionService.listMine()
            let match = groups?.first { $0.id == visionGroupId }
            self.visionColorHex = match?.colorHex
        }
    }
    
    // MARK: - Static Formatters
    
    static func formatTime(_ date: Date) -> String {
        date.toTimeString()
    }
}
