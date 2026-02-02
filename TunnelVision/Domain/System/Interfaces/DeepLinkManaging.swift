import Foundation

@MainActor
public protocol DeepLinkManaging: AnyObject {
    func handleURL(_ url: URL) -> Bool
    func presentHabit(id: UUID)
    func presentActiveHabit()
    func dismiss()
    func checkPendingShieldDeepLink()
}
