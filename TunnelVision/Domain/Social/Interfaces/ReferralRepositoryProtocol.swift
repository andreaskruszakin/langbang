import Foundation

public protocol ReferralRepositoryProtocol: Sendable {
    func fetchSummary() async throws -> ReferralSummary
    func lookupUserId(byReferralCode code: String) async throws -> UUID?
}
