import Foundation
import Observation

@MainActor
@Observable
final class ReferralDebugViewModel {
    private let referralService: any ReferralServiceProtocol

    var summary: ReferralSummary?
    var isLoading: Bool = false
    var errorMessage: String?

    init(referralService: any ReferralServiceProtocol) {
        self.referralService = referralService
    }

    func load() {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        Task { @MainActor in
            do {
                summary = try await referralService.fetchSummary()
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }
}
