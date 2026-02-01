import Foundation

@MainActor
public protocol KeyboardDismissing {
    func dismissKeyboard()
    func selectAll()
}
