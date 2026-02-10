import SwiftUI
import Observation

/// Manages deep link routing for the app, including habit detail navigation from shield actions.
@MainActor
@Observable
final class DeepLinkManager: DeepLinkManaging {
    private var shieldRepository: ShieldRepositoryProtocol?
    
    /// Configures the manager with required dependencies
    func configure(shieldRepository: ShieldRepositoryProtocol) {
        self.shieldRepository = shieldRepository
    }
    
    /// Route for presenting habit detail from deep link
    struct HabitRoute: Identifiable, Equatable {
        let id = UUID()
        let habitId: UUID
    }

    /// Route for processing referral invite links.
    struct FriendInviteRoute: Identifiable, Equatable {
        let id = UUID()
        let referralCode: String
    }

    var activeHabitRoute: HabitRoute?
    var activeFriendInviteRoute: FriendInviteRoute?
    
    #if canImport(UIKit)
    private let haptics = UIImpactFeedbackGenerator(style: .light)
    #endif
    
    init() {}
    
    // MARK: - URL Handling
    
    /// Handles a deep link URL. Returns true if the URL was handled.
    /// Supported formats:
    /// - tunnelvision://habit/{habitId}
    /// - tunnelvision://habit (uses active habit from ShieldRepositoryProtocol)
    /// - tunnelvision://invite-friend?referralCode=ABC123
    /// - https://app.tunnelvision.one/?referralCode=ABC123
    /// - https://app.tunnelvision.one/invite-friend?referralCode=ABC123
    @discardableResult
    func handleURL(_ url: URL) -> Bool {
        if handleReferralInviteLink(url) {
            return true
        }

        guard url.scheme == "tunnelvision" else { return false }
        
        #if DEBUG
        print("🔗 [DeepLinkManager] Handling URL: \(url)")
        #endif
        
        switch url.host {
        case "habit":
            return handleHabitLink(url)
        case "habits":
            return true
        case "invite-friend", "invite":
            return handleSchemeReferralInviteLink(url)
        case "auth-callback":
            // Auth callbacks are handled by the auth manager
            return false
        default:
            #if DEBUG
            print("⚠️ [DeepLinkManager] Unknown deep link host: \(url.host ?? "nil")")
            #endif
            return false
        }
    }
    
    // MARK: - Habit Navigation
    
    /// Opens the habit detail view for the specified habit ID.
    func presentHabit(id: UUID) {
        #if DEBUG
        print("📌 [DeepLinkManager] presentHabit(id=\(id.uuidString))")
        #endif
        
        #if canImport(UIKit)
        haptics.prepare()
        haptics.impactOccurred()
        #endif
        
        activeHabitRoute = HabitRoute(habitId: id)
    }
    
    /// Opens the habit detail view for the currently blocking habit.
    func presentActiveHabit() {
        if let habitId = shieldRepository?.activeHabitId {
            presentHabit(id: habitId)
        } else {
            #if DEBUG
            print("⚠️ [DeepLinkManager] No active habit to present")
            #endif
        }
    }
    
    func dismiss() {
        activeHabitRoute = nil
    }

    func clearFriendInviteRoute() {
        activeFriendInviteRoute = nil
    }
    
    // MARK: - Private
    
    private func handleHabitLink(_ url: URL) -> Bool {
        // Extract habit ID from path: tunnelvision://habit/{habitId}
        let pathComponents = url.pathComponents.filter { $0 != "/" }
        
        if let habitIdString = pathComponents.first,
           let habitId = UUID(uuidString: habitIdString) {
            presentHabit(id: habitId)
            return true
        }
        
        // No habit ID in URL - try to use the active blocking habit
        presentActiveHabit()
        return true
    }

    private func handleReferralInviteLink(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = url.host?.lowercased(),
              host == "app.tunnelvision.one" || host == "applink.tunnelvision.so" else {
            return false
        }

        guard let referralCode = extractReferralCode(from: url) else {
            return false
        }

        #if DEBUG
        print("🔗 [DeepLinkManager] Referral invite link detected for code: \(referralCode)")
        #endif

        activeFriendInviteRoute = FriendInviteRoute(referralCode: referralCode)
        return true
    }

    private func handleSchemeReferralInviteLink(_ url: URL) -> Bool {
        guard let referralCode = extractReferralCode(from: url) else {
            return false
        }

        #if DEBUG
        print("🔗 [DeepLinkManager] Scheme invite detected for code: \(referralCode)")
        #endif

        activeFriendInviteRoute = FriendInviteRoute(referralCode: referralCode)
        return true
    }

    private func extractReferralCode(from url: URL) -> String? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let referralCode = components.queryItems?
                .first(where: { $0.name.lowercased() == "referralcode" })?
                .value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .uppercased(),
              isValidReferralCode(referralCode) else {
            return nil
        }

        return referralCode
    }

    private func isValidReferralCode(_ code: String) -> Bool {
        guard code.count == 6 else { return false }
        return code.allSatisfy { $0.isLetter || $0.isNumber }
    }
    
    // MARK: - Shield Deep Link Check
    
    /// Checks for pending deep link from shield extension and handles it.
    /// Call this on app launch/foreground.
    func checkPendingShieldDeepLink() {
        let defaults = UserDefaults(suiteName: "group.com.davidpukha.TunnelVision")
        
        if let pendingLink = defaults?.string(forKey: "pendingDeepLink"),
           let url = URL(string: pendingLink) {
            // Clear the pending link
            defaults?.removeObject(forKey: "pendingDeepLink")
            defaults?.synchronize()
            
            #if DEBUG
            print("🔗 [DeepLinkManager] Found pending shield deep link: \(pendingLink)")
            #endif
            
            // Handle with a small delay to ensure UI is ready
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(500))
                _ = handleURL(url)
            }
        }
    }
}
