import SwiftUI

/// Secondary button with subtle styling.
/// Uses iOS 26 Liquid Glass when available, falls back to dark background.
///
/// Usage:
/// ```swift
/// SecondaryButton(title: "Skip") { skip() }
/// SecondaryButton(title: "Share", systemImage: "square.and.arrow.up") { share() }
/// ```
public struct SecondaryButton: View {
    public let title: String
    public var systemImage: String? = nil
    public var isLoading: Bool = false
    public var isDisabled: Bool = false
    public let action: () -> Void
    
    public init(
        title: String,
        systemImage: String? = nil,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.action = action
    }
    
    public var body: some View {
        if #available(iOS 26.0, *) {
            glassButton
        } else {
            fallbackButton
        }
    }
    
    // MARK: - iOS 26+ Glass Style
    
    @available(iOS 26.0, *)
    private var glassButton: some View {
        Button(action: action) {
            buttonContent
                .frame(maxWidth: .infinity)
                .frame(height: ButtonTokens.glassHeight)
        }
        .buttonStyle(.glassProminent)
        .tint(ButtonTokens.secondaryTint)
        .foregroundStyle(.white)
        .disabled(isLoading || isDisabled)
    }
    
    // MARK: - Fallback Style (< iOS 26)
    
    private var fallbackButton: some View {
        Button(action: action) {
            buttonContent
                .padding(.vertical, ButtonTokens.verticalPadding)
                .frame(maxWidth: .infinity)
        }
        .disabled(isLoading || isDisabled)
        .background(ButtonTokens.darkBackground)
        .clipShape(RoundedRectangle(cornerRadius: ButtonTokens.cornerRadius, style: .continuous))
    }
    
    // MARK: - Shared Content
    
    private var buttonContent: some View {
        HStack(spacing: 6) {
            if isLoading {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.white)
            } else if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: ButtonTokens.iconSize))
                    .foregroundStyle(.white)
                    .frame(width: 20, height: 20)
            }
            Text(title)
                .font(ButtonTokens.font)
                .foregroundStyle(.white)
        }
    }
}

// MARK: - Previews

#Preview("Secondary Button States") {
    VStack(spacing: 16) {
        SecondaryButton(title: "Skip for now") {}
        
        SecondaryButton(title: "Share Profile", systemImage: "square.and.arrow.up") {}
        
        SecondaryButton(title: "Sign in with Apple", systemImage: "apple.logo") {}
        
        SecondaryButton(title: "Loading…", isLoading: true) {}
        
        SecondaryButton(title: "Disabled", isDisabled: true) {}
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
