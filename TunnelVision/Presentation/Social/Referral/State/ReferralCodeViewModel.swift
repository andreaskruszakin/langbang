import Foundation
import Observation

@MainActor
@Observable
final class ReferralCodeViewModel {
    private let authStore: AuthStoreProtocol
    private let referralService: ReferralServiceProtocol

    var inviterName: String
    var displayName: String
    var referralCode: String
    var avatarURL: String?
    var rewardTitle: String
    var rewardSubtitle: String
    var shareURL: URL?
    var shareMessage: String
    var referralCount: Int
    var referralGoal: Int
    var offerCode: String?

    init(
        authStore: AuthStoreProtocol,
        referralService: ReferralServiceProtocol,
        rewardTitle: String = "Get 30 Days of Tunnelvision PRO, for free!",
        rewardSubtitle: String = "Feeling lonely? Earn 1 Month of Tunnelvision Pro when 5 friends sign up.",
        referralGoal: Int = 5
    ) {
        self.authStore = authStore
        self.referralService = referralService

        let profile = authStore.userProfile
        let resolvedName = profile?.displayName.isEmpty == false ? profile?.displayName : profile?.username

        self.inviterName = resolvedName ?? "You"
        self.displayName = "TUNNELVISION"
        self.referralCode = "------"
        self.avatarURL = profile?.profileImageUrl
        self.rewardTitle = rewardTitle
        self.rewardSubtitle = rewardSubtitle
        self.shareURL = URL(string: AuthConstants.referralBaseURL)
        self.shareMessage = "Join me on TunnelVision!"
        self.referralCount = 0
        self.referralGoal = referralGoal
        self.offerCode = nil
    }

    func load() async {
        do {
            let summary = try await referralService.fetchSummary()
            referralCode = summary.code
            referralCount = summary.count
            referralGoal = summary.goal
            offerCode = summary.offerCode
            shareMessage = "Join me on TunnelVision! Use my referral code \(summary.code)."
        } catch {
            // Keep last known values; surface if needed later.
        }
    }
}
