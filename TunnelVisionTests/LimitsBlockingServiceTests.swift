import XCTest
@testable import TunnelVision

@MainActor
final class LimitsBlockingServiceTests: XCTestCase {
    private enum StorageKeys {
        static let appGroupId = "group.com.davidpukha.TunnelVision"
        static let persistentLimitBlocks = "limits.persistentLimitBlocks"
        static let dailyLimitThresholdConfigurations = "limits.dailyLimitThresholdConfigurations"
        static let activeDailyLimitBlocks = "limits.activeDailyLimitBlocks"
        static let monitoredDailyLimitIds = "limits.monitoredDailyLimitIds"
        static let temporaryAccessGrants = "limits.temporaryAccessGrants"
        static let monitoredTemporaryAccessGrantIds = "limits.monitoredTemporaryAccessGrantIds"
        static let scheduledHabitBlocks = "scheduledHabitBlocks"
    }

    override func setUp() {
        super.setUp()
        clearSharedLimitState()
    }

    override func tearDown() {
        clearSharedLimitState()
        super.tearDown()
    }

    func testProcessApprovedRequestsPersistsExactApprovalExpiry() async throws {
        let approvalTime = Date().addingTimeInterval(-17)
        let requestId = UUID()
        let row = UnlockRequestRow(
            id: requestId,
            requesterId: UUID(),
            approverId: UUID(),
            requestedApplicationToken: Data("token".utf8).base64EncodedString(),
            requestedCategoryToken: nil,
            timeRequestedMinutes: 5,
            pleaMessage: "please",
            responseMessage: "ok",
            status: "approved",
            createdAt: approvalTime.addingTimeInterval(-60),
            updatedAt: approvalTime
        )

        let focusService = FakeFocusService()
        let service = makeService(
            limitsRepository: StubLimitsRepository(),
            unlockRequestRepository: StubUnlockRequestRepository(outgoingRows: [row]),
            focusService: focusService,
            sessionProvider: StubSessionProvider(userId: row.requesterId)
        )

        await service.processApprovedRequests()

        let persisted = try XCTUnwrap(loadTemporaryAccessGrants().first)
        XCTAssertEqual(persisted.id, requestId)
        XCTAssertEqual(persisted.expiry.timeIntervalSince1970, approvalTime.addingTimeInterval(5 * 60).timeIntervalSince1970, accuracy: 0.001)
        XCTAssertEqual(focusService.events.count, 2)

        guard case .grantAccess(let exemption) = focusService.events[0] else {
            return XCTFail("Expected the first event to grant temporary access")
        }
        XCTAssertEqual(exemption.id, requestId)
    }

    func testProcessApprovedRequestsSkipsExpiredApprovals() async {
        let now = Date()
        let row = UnlockRequestRow(
            id: UUID(),
            requesterId: UUID(),
            approverId: UUID(),
            requestedApplicationToken: Data("token".utf8).base64EncodedString(),
            requestedCategoryToken: nil,
            timeRequestedMinutes: 1,
            pleaMessage: "please",
            responseMessage: "late",
            status: "approved",
            createdAt: now.addingTimeInterval(-360),
            updatedAt: now.addingTimeInterval(-180)
        )

        let focusService = FakeFocusService()
        let service = makeService(
            limitsRepository: StubLimitsRepository(),
            unlockRequestRepository: StubUnlockRequestRepository(outgoingRows: [row]),
            focusService: focusService,
            sessionProvider: StubSessionProvider(userId: row.requesterId)
        )

        await service.processApprovedRequests()

        XCTAssertTrue(loadTemporaryAccessGrants().isEmpty)
        XCTAssertTrue(focusService.events.isEmpty)
    }

    func testRefreshBlockingPrunesExpiredTemporaryAccessGrants() async {
        let expired = TemporaryAccessGrantSnapshot(
            id: UUID(),
            requestedApplicationToken: Data("expired".utf8).base64EncodedString(),
            requestedCategoryToken: nil,
            expiry: Date().addingTimeInterval(-60)
        )
        let active = TemporaryAccessGrantSnapshot(
            id: UUID(),
            requestedApplicationToken: Data("active".utf8).base64EncodedString(),
            requestedCategoryToken: nil,
            expiry: Date().addingTimeInterval(300)
        )
        saveTemporaryAccessGrants([expired, active])

        let service = makeService(
            limitsRepository: StubLimitsRepository(),
            unlockRequestRepository: StubUnlockRequestRepository(),
            focusService: FakeFocusService(),
            sessionProvider: StubSessionProvider(userId: UUID())
        )

        await service.refreshBlocking()

        XCTAssertEqual(loadTemporaryAccessGrants().map(\.id), [active.id])
    }

    private func makeService(
        limitsRepository: StubLimitsRepository,
        unlockRequestRepository: StubUnlockRequestRepository,
        focusService: FakeFocusService,
        sessionProvider: StubSessionProvider
    ) -> LimitsBlockingService {
        LimitsBlockingService(
            limitsRepository: limitsRepository,
            unlockRequestRepository: unlockRequestRepository,
            focusOrchestrator: focusService,
            scheduleBlockingStore: ScheduleBlockingStore(appGroup: AppGroupManager()),
            sessionProvider: sessionProvider
        )
    }

    private func clearSharedLimitState() {
        guard let defaults = UserDefaults(suiteName: StorageKeys.appGroupId) else { return }
        [
            StorageKeys.persistentLimitBlocks,
            StorageKeys.dailyLimitThresholdConfigurations,
            StorageKeys.activeDailyLimitBlocks,
            StorageKeys.monitoredDailyLimitIds,
            StorageKeys.temporaryAccessGrants,
            StorageKeys.monitoredTemporaryAccessGrantIds,
            StorageKeys.scheduledHabitBlocks
        ].forEach(defaults.removeObject(forKey:))
        defaults.synchronize()
    }

    private func loadTemporaryAccessGrants() -> [TemporaryAccessGrantSnapshot] {
        guard
            let defaults = UserDefaults(suiteName: StorageKeys.appGroupId),
            let data = defaults.data(forKey: StorageKeys.temporaryAccessGrants),
            let grants = try? JSONDecoder().decode([TemporaryAccessGrantSnapshot].self, from: data)
        else {
            return []
        }

        return grants
    }

    private func saveTemporaryAccessGrants(_ grants: [TemporaryAccessGrantSnapshot]) {
        guard
            let defaults = UserDefaults(suiteName: StorageKeys.appGroupId),
            let data = try? JSONEncoder().encode(grants)
        else {
            return
        }

        defaults.set(data, forKey: StorageKeys.temporaryAccessGrants)
        defaults.synchronize()
    }
}

private struct TemporaryAccessGrantSnapshot: Codable, Identifiable {
    let id: UUID
    let requestedApplicationToken: String?
    let requestedCategoryToken: String?
    let expiry: Date
}

@MainActor
private final class FakeFocusService: FocusServiceProtocol {
    var state: FocusState = .idle
    var authorizationStatus: FocusAuthorizationStatus = .notDetermined
    private(set) var events: [FocusEvent] = []

    func requestAuthorization() async -> Bool { false }

    func send(_ event: FocusEvent) {
        events.append(event)
    }
}

private final class StubSessionProvider: AuthSessionProviding {
    private let session: UserSession?

    init(userId: UUID?) {
        if let userId {
            self.session = UserSession(userId: userId, email: nil)
        } else {
            self.session = nil
        }
    }

    func getCurrentSession() -> UserSession? {
        session
    }
}

private final class StubLimitsRepository: LimitsRepositoryProtocol {
    func fetchDailyLimits(userId: UUID) async throws -> [DailyLimit] { [] }
    func createDailyLimit(userId: UUID, appName: String, appBundleId: String?, minutesPerDay: Int, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String], webDomainTokens: [String]) async throws -> DailyLimit { throw RepositoryStubError.notStubbed }
    func deleteDailyLimit(id: UUID) async throws {}
    func fetchFocusSchedules(userId: UUID) async throws -> [FocusSchedule] { [] }
    func createFocusSchedule(userId: UUID, name: String, emoji: String, startHour: Int, startMinute: Int, endHour: Int, endMinute: Int, activeDays: Set<Weekday>, blockedApps: [(name: String, bundleId: String?, appTokens: [String], categoryTokens: [String], webDomainTokens: [String])]) async throws -> FocusSchedule { throw RepositoryStubError.notStubbed }
    func updateFocusScheduleActive(id: UUID, isActive: Bool) async throws {}
    func deleteFocusSchedule(id: UUID) async throws {}
    func fetchPublicHabitCompletions(userId: UUID, dayKey: String) async throws -> [(habitId: UUID, completed: Bool)] { [] }
    func fetchAlwaysBlockedApps(userId: UUID) async throws -> [BlockedAppInfo] { [] }
    func addAlwaysBlockedApp(userId: UUID, appName: String, appBundleId: String?, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String], webDomainTokens: [String]) async throws -> BlockedAppInfo { throw RepositoryStubError.notStubbed }
    func removeAlwaysBlockedApp(id: UUID) async throws {}
    func notifyFriendsOfLimitChange(userId: UUID, action: String, appName: String?) async throws {}
}

private final class StubUnlockRequestRepository: UnlockRequestRepositoryProtocol {
    let outgoingRows: [UnlockRequestRow]

    init(outgoingRows: [UnlockRequestRow] = []) {
        self.outgoingRows = outgoingRows
    }

    func fetchIncomingRequests(approverId: UUID) async throws -> [UnlockRequestRow] { [] }
    func fetchOutgoingRequests(requesterId: UUID) async throws -> [UnlockRequestRow] { outgoingRows }
    func createUnlockRequest(requesterId: UUID, approverId: UUID, requestedApplicationToken: String?, requestedCategoryToken: String?, timeMinutes: Int, plea: String) async throws -> UnlockRequestRow { throw RepositoryStubError.notStubbed }
    func deleteRequest(id: UUID) async throws {}
    func respondToRequest(id: UUID, status: String, responseMessage: String?) async throws {}
    func sendNotification(requestId: UUID) async throws -> UnlockRequestNotificationDelivery { .init(delivered: false, message: nil) }
}
