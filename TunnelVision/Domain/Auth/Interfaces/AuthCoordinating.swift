import Foundation

@MainActor
public protocol AuthCoordinating {
    func syncWidgetTokenIfNeeded()
    func registerPushToken(_ token: String)
}
