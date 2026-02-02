import Foundation

@MainActor
public protocol KeyboardDismissingProtocol {
    func dismissKeyboard()
    func selectAll()
}
