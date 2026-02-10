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

        let resolvedInviterName = resolvedName ?? "You"

        self.inviterName = resolvedInviterName
        self.displayName = "TUNNELVISION"
        self.referralCode = "------"
        self.avatarURL = profile?.profileImageUrl
        self.rewardTitle = rewardTitle
        self.rewardSubtitle = rewardSubtitle
        self.shareURL = Self.makeShareURL(referralCode: nil, inviter: resolvedInviterName)
        self.shareMessage = "Hey, consider this your TunnelVision deep-focus invite."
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
            shareURL = Self.makeShareURL(referralCode: summary.code, inviter: inviterName)
            shareMessage = "Hey, consider this your TunnelVision deep-focus invite. Tap the link or use my referral code \(summary.code) to start using TunnelVision and get a chance at 30 free days of PRO."
        } catch {
            // Keep last known values; surface if needed later.
        }
    }

    private static func makeShareURL(referralCode: String?, inviter: String?) -> URL? {
        var components = URLComponents(string: "https://app.tunnelvision.one/invite-friend")
        var queryItems: [URLQueryItem] = []
        if let referralCode, !referralCode.isEmpty {
            queryItems.append(URLQueryItem(name: "referralCode", value: referralCode))
        }
        if let inviter, !inviter.isEmpty {
            queryItems.append(URLQueryItem(name: "inviter", value: inviter))
        }
        if !queryItems.isEmpty {
            components?.queryItems = queryItems
        }
        return components?.url
    }
}
