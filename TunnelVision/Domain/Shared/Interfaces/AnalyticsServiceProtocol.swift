import Foundation

public protocol AnalyticsServiceProtocol: Sendable {
    func logEvent(_ name: String, parameters: [String: Any]?)
    func setUserProperty(_ name: String, value: String?)
    func setUserId(_ userId: String?)
}
