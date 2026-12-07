import SwiftUI

extension View {
    /// iOS 26 toolbar shared background visibility shim.
    /// Keep the call site as `.sharedBackgroundVisibility(.hidden)`.
    func sharedBackgroundVisibility(_ visibility: Visibility) -> some View {
        toolbarBackgroundVisibility(visibility, for: .navigationBar)
    }
}
