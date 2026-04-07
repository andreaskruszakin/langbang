import Foundation

public enum RequestActionOutcome: Sendable, Equatable {
    case success
    case successWithWarning(String)
}

public protocol LimitsServiceProtocol: Sendable {
    // MARK: - Limits
    func fetchAllLimits() async throws -> (dailyLimits: [DailyLimit], focusSchedules: [FocusSchedule], alwaysBlocked: [BlockedAppInfo])
    func createDailyLimit(appName: String, appBundleId: String?, minutesPerDay: Int, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String]) async throws -> DailyLimit
    func deleteDailyLimit(id: UUID) async throws
    func createFocusSchedule(name: String, emoji: String, startHour: Int, startMinute: Int, endHour: Int, endMinute: Int, activeDays: Set<Weekday>, blockedApps: [(name: String, bundleId: String?, appTokens: [String], categoryTokens: [String])]) async throws -> FocusSchedule
    func toggleFocusSchedule(id: UUID, isActive: Bool) async throws
    func deleteFocusSchedule(id: UUID) async throws
    func addAlwaysBlockedApp(appName: String, appBundleId: String?, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String]) async throws -> BlockedAppInfo
    func removeAlwaysBlockedApp(id: UUID) async throws

    // MARK: - Unlock Requests
    func fetchRequests() async throws -> (incoming: [UnlockRequest], outgoing: [UnlockRequest])
    func sendUnlockRequest(
        to approverId: UUID,
        requestedApplicationToken: String?,
        requestedCategoryToken: String?,
        timeMinutes: Int,
        plea: String
    ) async throws -> RequestActionOutcome
    func cancelRequest(id: UUID) async throws
    func approveRequest(id: UUID, responseMessage: String?) async throws -> RequestActionOutcome
    func denyRequest(id: UUID, responseMessage: String?) async throws -> RequestActionOutcome
}
