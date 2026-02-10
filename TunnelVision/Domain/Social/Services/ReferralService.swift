import Foundation

final class ReferralService: ReferralServiceProtocol {
    private let repository: ReferralRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

    init(repository: ReferralRepositoryProtocol, sessionProvider: AuthSessionProviding) {
        self.repository = repository
        self.sessionProvider = sessionProvider
    }

    func fetchSummary() async throws -> ReferralSummary {
        guard sessionProvider.getCurrentSession() != nil else {
            throw DomainError.notAuthenticated
        }
        return try await repository.fetchSummary()
    }

    func lookupUserId(byReferralCode code: String) async throws -> UUID? {
        guard sessionProvider.getCurrentSession() != nil else {
            throw DomainError.notAuthenticated
        }
        return try await repository.lookupUserId(byReferralCode: code)
    }
}
