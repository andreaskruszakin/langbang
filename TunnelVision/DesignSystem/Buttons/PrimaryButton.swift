import SwiftUI

/// Primary CTA button with prominent styling.
/// Uses iOS 26 Liquid Glass when available, falls back to solid fill.
///
/// Usage:
/// ```swift
/// PrimaryButton(title: "Continue") { doSomething() }
/// PrimaryButton(title: "Save", systemImage: "checkmark", isLoading: isSaving) { save() }
/// ```
public struct PrimaryButton: View {
    public let title: String
    public var systemImage: String? = nil
    public var tintColor: Color = .white
    public var foregroundColor: Color = .black
    public var isLoading: Bool = false
    public var isDisabled: Bool = false
    public let action: () -> Void
    
    public init(
        title: String,
        systemImage: String? = nil,
        tintColor: Color = .white,
        foregroundColor: Color = .black,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.tintColor = tintColor
        self.foregroundColor = foregroundColor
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
        .tint(effectiveTint)
        .foregroundStyle(foregroundColor)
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
        .background(effectiveTint)
        .clipShape(RoundedRectangle(cornerRadius: ButtonTokens.cornerRadius, style: .continuous))
    }
    
    // MARK: - Shared Content
    
    private var buttonContent: some View {
        HStack(spacing: 8) {
            if isLoading {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(foregroundColor)
            }
            if let systemImage {
                Image(systemName: systemImage)
                    .fontWeight(.semibold)
                    .foregroundStyle(foregroundColor)
            }
            Text(title)
                .font(ButtonTokens.font)
                .foregroundStyle(foregroundColor)
        }
    }
    
    private var effectiveTint: Color {
        (isLoading || isDisabled) ? tintColor.opacity(0.5) : tintColor
    }
}

// MARK: - Previews

#Preview("Primary Button States") {
    VStack(spacing: 16) {
        PrimaryButton(title: "Continue") {}
        
        PrimaryButton(title: "With Icon", systemImage: "arrow.right") {}
        
        PrimaryButton(title: "Loading…", isLoading: true) {}
        
        PrimaryButton(title: "Disabled", isDisabled: true) {}
        
        PrimaryButton(
            title: "Custom Colors",
            tintColor: .blue,
            foregroundColor: .white
        ) {}
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
