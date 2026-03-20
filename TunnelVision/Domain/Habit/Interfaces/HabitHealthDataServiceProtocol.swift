import Foundation

public protocol HabitHealthDataServiceProtocol: Sendable {
    func isAvailable() -> Bool
    func authorizationStatus(for metric: HabitHealthMetric) -> HabitHealthAuthorizationStatus
    func requestReadAuthorization(for metrics: Set<HabitHealthMetric>) async throws -> Bool
    func fetchDailyValue(for metric: HabitHealthMetric, date: Date, timeZone: TimeZone) async throws -> Double
}

