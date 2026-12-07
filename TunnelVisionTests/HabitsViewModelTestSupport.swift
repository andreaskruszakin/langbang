import Foundation
@testable import TunnelVision

extension HabitsViewModel {
    @MainActor convenience init(queryService: HabitQueryServiceProtocol) {
        self.init(
            queryService: queryService,
            occurrenceService: TestOccurrenceService()
        )
    }

    @MainActor convenience init(
        queryService: HabitQueryServiceProtocol,
        occurrenceService: OccurrenceServiceProtocol
    ) {
        let container = MockAppContainer()
        let authStore = TestAuthStore()

        self.init(
            habitFacade: TestHabitFacade(
                base: container.habitFacade,
                queryService: queryService,
                occurrenceService: occurrenceService
            ),
            systemServices: TestSystemServicesBundle(),
            giftCardManager: TestGiftCardOfferManager(),
            subscriptionManager: TestSubscriptionManager(),
            authStore: authStore,
            progressStore: DayProgressStore(),
            soundService: TestSoundService(),
            analyticsService: nil,
            reflectionAvailabilityProvider: TestAIAvailabilityProvider(),
            rewardCardPersistenceService: RewardCardPersistenceService(
                repository: TestRewardCardRepository(),
                sessionProvider: authStore
            ),
            healthLinkRepository: TestHealthLinkRepository(),
            healthDataService: TestHealthDataService()
        )
    }
}

@MainActor
private final class TestHabitFacade: @MainActor HabitFacadeProtocol {
    private let wrappedData: HabitDataFacade
    private let wrappedActions: HabitActionFacade
    private let wrappedAccount: HabitAccountFacade
    private let wrappedDetailProgressService: HabitDetailProgressServiceProtocol
    private let wrappedBlockConfigService: HabitBlockConfigServiceProtocol

    let visionService: VisionServiceProtocol

    init(
        base: HabitFacadeProtocol,
        queryService: HabitQueryServiceProtocol,
        occurrenceService: OccurrenceServiceProtocol
    ) {
        self.wrappedData = TestHabitDataFacade(base: base.data, queryService: queryService)
        self.wrappedActions = TestHabitActionFacade(
            base: base.actions,
            occurrenceService: occurrenceService,
            blockingCoordinator: TestBlockingCoordinator()
        )
        self.wrappedAccount = base.account
        self.wrappedDetailProgressService = base.detailProgressService
        self.wrappedBlockConfigService = TestHabitBlockConfigService()
        self.visionService = TestVisionService()
    }

    var data: HabitDataFacade { wrappedData }
    var actions: HabitActionFacade { wrappedActions }
    var account: HabitAccountFacade { wrappedAccount }
    var detailProgressService: HabitDetailProgressServiceProtocol { wrappedDetailProgressService }
    var blockConfigService: HabitBlockConfigServiceProtocol { wrappedBlockConfigService }
}

private struct TestHabitDataFacade: HabitDataFacade {
    let base: HabitDataFacade
    let queryService: HabitQueryServiceProtocol

    var repository: HabitRepositoryProtocol { base.repository }
    var feed: HabitFeedRepositoryProtocol { base.feed }
    var query: HabitQueryServiceProtocol { queryService }
    var orderStore: HabitOrderStoringProtocol { base.orderStore }
    var disableState: HabitDisableStateProtocol { base.disableState }
}

private struct TestHabitActionFacade: HabitActionFacade {
    let base: HabitActionFacade
    let occurrenceService: OccurrenceServiceProtocol
    let blockingCoordinator: BlockingCoordinatorProtocol

    var occurrence: OccurrenceServiceProtocol { occurrenceService }
    var mutation: HabitMutationServiceProtocol { base.mutation }
    var blocking: BlockingCoordinatorProtocol { blockingCoordinator }
}

@MainActor
private final class TestSystemServicesBundle: @MainActor SystemServicesBundleProtocol, @unchecked Sendable {
    let blockingCoordinator: BlockingCoordinatorProtocol = TestBlockingCoordinator()
    let scheduleBlockingService: ScheduleBlockingServiceProtocol = TestScheduleBlockingService()
    let timerRecoveryCoordinator: RecoverableTimerCoordinatorProtocol = TestTimerRecoveryCoordinator()
    let shieldRepository: ShieldRepositoryProtocol = TestShieldRepository()
    let persistedTimerRepository: PersistedTimerRepositoryProtocol = TestPersistedTimerRepository()
    let screenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol = TestScreenTimeAuthorizationService()
    let liveActivityService: HabitLiveActivityManaging = TestHabitLiveActivityManager()
}

@MainActor
private final class TestBlockingCoordinator: BlockingCoordinatorProtocol, @unchecked Sendable {
    var authorizationStatus: AppBlockingAuthorizationStatus = .approved

    func startBlocking(habitId: UUID, payloads: [HabitBlockPayload], duration: TimeInterval?) async -> Bool { true }
    func startBlocking(instance: HabitInstance) async -> Bool { true }
    func stopBlocking(habitId: UUID) {}
    func isBlockingActive(for habitId: UUID) -> Bool { false }
    func requestAuthorization() async -> Bool { true }
}

@MainActor
private final class TestScheduleBlockingService: ScheduleBlockingServiceProtocol, @unchecked Sendable {
    func refreshSchedules() async {}
    func clearAllSchedules() {}
    func removeSchedule(habitId: UUID) {}
}

private final class TestTimerRecoveryCoordinator: RecoverableTimerCoordinatorProtocol {
    func reconcileActiveTimerBlocks() async {}
}

private final class TestShieldRepository: ShieldRepositoryProtocol, @unchecked Sendable {
    var activeHabitId: UUID?
    var activeHabitName: String?
    var activeHabitEmoji: String?
    var activeVisionName: String?

    private var resets: Set<String> = []

    func setActiveHabit(id: UUID?, name: String?, emoji: String?) {
        activeHabitId = id
        activeHabitName = name
        activeHabitEmoji = emoji
    }

    func setActiveHabit(_ name: String?, emoji: String?) {
        activeHabitName = name
        activeHabitEmoji = emoji
    }

    func setActiveVision(_ name: String?) {
        activeVisionName = name
    }

    func clearContext() {
        activeHabitId = nil
        activeHabitName = nil
        activeHabitEmoji = nil
        activeVisionName = nil
    }

    func setBreakState(habitId: UUID, startTime: Date?, endTime: Date?, durationMinutes: Int) {}
    func removeBreakState(habitId: UUID) {}
    func getBreakState(habitId: UUID) -> (startTime: Date?, endTime: Date?, durationMinutes: Int)? { nil }

    func markAsReset(habitId: UUID, dayKey: String) {
        resets.insert(resetKey(habitId: habitId, dayKey: dayKey))
    }

    func clearReset(habitId: UUID, dayKey: String) {
        resets.remove(resetKey(habitId: habitId, dayKey: dayKey))
    }

    func wasResetToday(habitId: UUID, dayKey: String) -> Bool {
        resets.contains(resetKey(habitId: habitId, dayKey: dayKey))
    }

    func clearAllResets(for habitId: UUID) {
        resets = resets.filter { !$0.hasPrefix(habitId.uuidString.lowercased()) }
    }

    private func resetKey(habitId: UUID, dayKey: String) -> String {
        "\(habitId.uuidString.lowercased())::\(dayKey)"
    }
}

private final class TestPersistedTimerRepository: PersistedTimerRepositoryProtocol {
    func save(_ timer: PersistedTimer) {}
    func remove(habitId: UUID) {}
    func getActiveTimers() -> [PersistedTimer] { [] }
    func getValidActiveTimers() -> [PersistedTimer] { [] }
    func clearAll() {}
}

private struct TestScreenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol {
    var authorizationStatus: ScreenTimeAuthorizationStatus { .approved }
    func requestAuthorization() async throws {}
}

@MainActor
private final class TestHabitLiveActivityManager: HabitLiveActivityManaging {
    func startOrUpdate(for instance: HabitInstance) async {}
    func end(habitId: UUID) async {}
    func endAll() async {}
}

@MainActor
private final class TestGiftCardOfferManager: GiftCardOfferManaging {
    func onHabitCompleted() {}
    func trackTrialStatus() async {}
}

@MainActor
private final class TestSubscriptionManager: SubscriptionManagerProtocol {
    var isPremium: Bool { true }
    var canUseScheduleAppBlocking: Bool { false }

    func canCreateHabit(currentCount: Int) -> Bool { true }
    func canCreateVision(currentCount: Int) -> Bool { true }
    func fetchHabitCount() async -> Int { 0 }
    func fetchVisionCount() async -> Int { 0 }
    func syncPremiumStatusToDatabase() async {}
}

private struct TestAuthStore: AuthStoreProtocol {
    @MainActor var isAuthenticated: Bool { false }
    @MainActor var userProfile: AppUser? { nil }
    @MainActor var session: UserSession? { nil }
    @MainActor var isLoading: Bool { false }
    @MainActor var error: String? { nil }
    @MainActor var lastDomainError: DomainError? { nil }
    @MainActor var isInitialized: Bool { true }

    func getCurrentSession() -> UserSession? { nil }
}

private struct TestSoundService: SoundServiceProtocol {
    @MainActor func play(_ sound: AppSound) {}
}

private struct TestAIAvailabilityProvider: AIModelAvailabilityProviding {
    func currentAvailability() -> AIModelAvailability { .notSupported }
}

private struct TestRewardCardRepository: RewardCardRepositoryProtocol {
    func cacheState(_ state: RewardCardState, for userId: UUID) {}
    func cachedState(userId: UUID) -> RewardCardState? { nil }
    func cachedUnlockedQuotes(userId: UUID) -> [UnlockedRewardQuote] { [] }
    func fetchState(userId: UUID) async throws -> RewardCardState? { nil }
    func saveState(_ state: RewardCardState, for userId: UUID) async throws {}
    func cacheUnlockedQuote(_ quote: RewardQuote, unlockedAt: Date, for userId: UUID) {}
    func fetchUnlockedQuotes(userId: UUID) async throws -> [UnlockedRewardQuote] { [] }
    func unlockQuote(_ quote: RewardQuote, unlockedAt: Date, for userId: UUID) async throws {}
}

private struct TestHealthLinkRepository: HabitHealthLinkRepositoryProtocol {
    func fetchHealthLink(habitId: UUID) async throws -> HabitHealthLink? { nil }
    func fetchHealthLinks(habitIds: [UUID]) async throws -> [HabitHealthLink] { [] }
    func upsertHealthLink(_ link: HabitHealthLink) async throws -> HabitHealthLink { link }
    func deleteHealthLink(habitId: UUID) async throws {}
}

private struct TestHealthDataService: HabitHealthDataServiceProtocol {
    func isAvailable() -> Bool { false }
    func authorizationStatus(for metric: HabitHealthMetric) -> HabitHealthAuthorizationStatus { .notDetermined }
    func requestReadAuthorization(for metrics: Set<HabitHealthMetric>) async throws -> Bool { false }
    func fetchDailyValue(for metric: HabitHealthMetric, date: Date, timeZone: TimeZone) async throws -> Double { 0 }
}

@MainActor
private final class TestVisionService: VisionServiceProtocol, @unchecked Sendable {
    func setOnboardingVision(name: String?, emoji: String?) {}
    func ensureDefaultVisionGroup() async throws -> VisionGroup { VisionGroup(id: UUID(), name: "Test", emoji: nil) }
    func listMine() async throws -> [VisionGroup] { [] }
    func listMine(limit: Int) async throws -> [VisionGroup] { [] }
    func listVisionGroupMetas(userId: UUID) async throws -> [VisionGroupMeta] { [] }
    func countHabits(in visionId: UUID) async throws -> Int { 0 }
    func create(name: String, emoji: String?, colorHex: String?) async throws -> VisionGroup {
        VisionGroup(id: UUID(), name: name, emoji: emoji, colorHex: colorHex)
    }
    func rename(id: UUID, name: String, emoji: String?, colorHex: String?) async throws -> VisionGroup {
        VisionGroup(id: id, name: name, emoji: emoji, colorHex: colorHex)
    }
    func clearCache() async {}
    func fetchLastUsedVision() async throws -> VisionGroup { VisionGroup(id: UUID(), name: "Test", emoji: nil) }
    func fetchMostRecentVision(excluding excludingId: UUID) async throws -> VisionGroup {
        VisionGroup(id: UUID(), name: "Test", emoji: nil)
    }
    func deleteVision(id: UUID) async throws {}
    func upsertVision(userId: UUID, visionId: UUID?, name: String, emoji: String, colorHex: String?) async throws -> UUID {
        visionId ?? UUID()
    }
}

@MainActor
private struct TestHabitBlockConfigService: HabitBlockConfigServiceProtocol {
    func fetchBlocks(for habitId: UUID) async throws -> [HabitBlockPayload] { [] }
    func replaceBlocks(for habitId: UUID, payloads: [HabitBlockPayload]) async throws {}
    func deleteBlocks(for habitId: UUID) async throws {}
    func hasBlocks(for habitId: UUID) async -> Bool { false }
    func countBlockedItems(for habitId: UUID) async -> Int { 0 }
}

private struct TestOccurrenceService: OccurrenceServiceProtocol {
    func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws {}

    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws -> HabitCompletion {
        HabitCompletion(dayKey: DomainDateUtils.dayKey(for: date))
    }

    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws {}
    func skip(habitId: UUID, date: Date) async throws {}
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws {}
}
