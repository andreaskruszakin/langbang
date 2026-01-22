import SwiftUI

/// Destructive action button (logout, delete, etc.).
/// Red text on dark background.
///
/// Usage:
/// ```swift
/// DestructiveButton(title: "Log Out") { logout() }
/// DestructiveButton(title: "Delete", isLoading: isDeleting) { delete() }
/// ```
public struct DestructiveButton: View {
    public let title: String
    public var isLoading: Bool = false
    public var isDisabled: Bool = false
    public let action: () -> Void
    
    public init(
        title: String,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.action = action
    }
    
    public var body: some View {
        Button(action: action) {
            Group {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .red))
                } else {
                    Text(title)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.red)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
        }
        .disabled(isLoading || isDisabled)
        .background(ButtonTokens.destructiveBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - Previews

#Preview("Destructive Button") {
    VStack(spacing: 16) {
        DestructiveButton(title: "Log Out") {}
        
        DestructiveButton(title: "Delete Account") {}
        
        DestructiveButton(title: "Deleting…", isLoading: true) {}
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
