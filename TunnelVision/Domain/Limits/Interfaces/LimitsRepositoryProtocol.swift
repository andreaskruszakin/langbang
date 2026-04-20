import Foundation

public protocol LimitsRepositoryProtocol: Sendable {
    // MARK: - Daily Limits
    func fetchDailyLimits(userId: UUID) async throws -> [DailyLimit]
    func createDailyLimit(userId: UUID, appName: String, appBundleId: String?, minutesPerDay: Int, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String], webDomainTokens: [String]) async throws -> DailyLimit
    func deleteDailyLimit(id: UUID) async throws

    // MARK: - Focus Schedules
    func fetchFocusSchedules(userId: UUID) async throws -> [FocusSchedule]
    func createFocusSchedule(userId: UUID, name: String, emoji: String, startHour: Int, startMinute: Int, endHour: Int, endMinute: Int, activeDays: Set<Weekday>, blockedApps: [(name: String, bundleId: String?, appTokens: [String], categoryTokens: [String], webDomainTokens: [String])]) async throws -> FocusSchedule
    func updateFocusScheduleActive(id: UUID, isActive: Bool) async throws
    func deleteFocusSchedule(id: UUID) async throws

    // MARK: - Public Habit Completion (for unlock request review)
    func fetchPublicHabitCompletions(userId: UUID, dayKey: String) async throws -> [(habitId: UUID, completed: Bool)]

    // MARK: - Always Blocked Apps
    func fetchAlwaysBlockedApps(userId: UUID) async throws -> [BlockedAppInfo]
    func addAlwaysBlockedApp(userId: UUID, appName: String, appBundleId: String?, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String], webDomainTokens: [String]) async throws -> BlockedAppInfo
    func removeAlwaysBlockedApp(id: UUID) async throws

    // MARK: - Friend Notifications
    /// Fan-out push notification to the user's accepted friends when they pause/delete an always-blocked app.
    /// Fire-and-forget: errors from the edge function must not block the primary action.
    func notifyFriendsOfLimitChange(userId: UUID, action: String, appName: String?) async throws
}
