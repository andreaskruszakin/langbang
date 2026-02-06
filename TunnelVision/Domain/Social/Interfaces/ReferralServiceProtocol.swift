import Foundation

public protocol ReferralServiceProtocol: Sendable {
    func fetchSummary() async throws -> ReferralSummary
    func lookupUserId(byReferralCode code: String) async throws -> UUID?
}
