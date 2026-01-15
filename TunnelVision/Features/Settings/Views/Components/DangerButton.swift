import SwiftUI

// MARK: - Danger Button (Logout)
/// Wrapper around DestructiveButton for backward compatibility.
/// - Note: Prefer using `DestructiveButton` directly for new code.
struct DangerButton: View {
    let title: String
    let isBusy: Bool
    let action: () -> Void

    var body: some View {
        DestructiveButton(
            title: title,
            isLoading: isBusy,
            action: action
        )
        .padding(.horizontal, 16)
    }
}

#Preview {
    ZStack { AppBackground()
        DangerButton(title: "Log Out", isBusy: false, action: {})
            .padding(.top, 40)
    }.preferredColorScheme(.dark)
}


