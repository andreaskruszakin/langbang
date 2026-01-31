import SwiftUI
import Observation

@MainActor
@Observable
final class ProfileRoutingManager {
    struct Route: Identifiable, Equatable {
        let id = UUID()
        let userId: UUID
        let prefill: PublicProfilePrefill?
    }

    var activeRoute: Route?

#if canImport(UIKit)
    private let haptics = UIImpactFeedbackGenerator(style: .light)
#endif

    func presentProfile(userId: UUID?, prefill: PublicProfilePrefill? = nil) {
        guard let userId else {
            #if DEBUG
            print("⚠️ [ProfileRoutingManager] presentProfile called with nil userId")
            #endif
            return
        }
        #if DEBUG
//        print("📌 [ProfileRoutingManager] presentProfile(userId=\(userId.uuidString.lowercased()), prefill=\(String(describing: prefill)))")
        #endif
        if activeRoute?.userId == userId && activeRoute?.prefill == prefill { return }
        #if canImport(UIKit)
        haptics.prepare()
        haptics.impactOccurred()
        #endif
        activeRoute = Route(userId: userId, prefill: prefill)
    }

    func presentProfile(userIdString: String?, prefill: PublicProfilePrefill? = nil) {
        guard let string = userIdString, let uuid = UUID(uuidString: string) else {
            #if DEBUG
            print("⚠️ [ProfileRoutingManager] presentProfile(userIdString invalid): \(userIdString ?? "nil")")
            #endif
            return
        }
        #if DEBUG
        print("📌 [ProfileRoutingManager] presentProfile(userIdString=\(string.lowercased()) -> \(uuid))")
        #endif
        presentProfile(userId: uuid, prefill: prefill)
    }

    func dismiss() {
        activeRoute = nil
    }
}

