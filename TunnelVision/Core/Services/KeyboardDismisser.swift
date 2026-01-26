import UIKit

@MainActor
protocol KeyboardDismissing {
    func dismissKeyboard()
    func selectAll()
}

@MainActor
struct SystemKeyboardDismisser: KeyboardDismissing {
    func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    func selectAll() {
        UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil)
    }
}
