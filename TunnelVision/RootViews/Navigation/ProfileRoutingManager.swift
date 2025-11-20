import SwiftUI

@MainActor
final class ProfileRoutingManager: ObservableObject {
    struct Route: Identifiable, Equatable {
        let id = UUID()
        let userId: UUID
    }

    @Published var activeRoute: Route?

#if canImport(UIKit)
    private let haptics = UIImpactFeedbackGenerator(style: .light)
#endif

    func presentProfile(userId: UUID?) {
        guard let userId else { return }
        if activeRoute?.userId == userId { return }
#if canImport(UIKit)
        haptics.prepare()
        haptics.impactOccurred()
#endif
        activeRoute = Route(userId: userId)
    }

    func presentProfile(userIdString: String?) {
        guard let string = userIdString, let uuid = UUID(uuidString: string) else { return }
        presentProfile(userId: uuid)
    }

    func dismiss() {
        activeRoute = nil
    }
}

