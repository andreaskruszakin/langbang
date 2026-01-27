import SwiftUI

/// Shared action button for Authentication and Onboarding screens.
/// Supports iOS 26+ glass effects and standard capsule fallback.
struct AuthActionButton: View {
    let title: String
    var icon: String? = nil
    let style: Style
    var isLoading: Bool = false
    let action: () -> Void

    enum Style {
        case primary   // Focused action (e.g. Create Account)
        case secondary // Subtle action (e.g. Email Sign In)
        case apple     // Apple Sign-In specific (White bg, black text, HIG compliant)
        case tertiary  // Plain text action (e.g. Skip)
        
        var tint: Color {
            switch self {
            case .primary, .apple: return .white
            case .secondary: return Color(.systemGray5)
            case .tertiary: return .clear
            }
        }
        
        var foreground: Color {
            switch self {
            case .primary, .apple: return .black
            case .secondary: return .white
            case .tertiary: return .gray
            }
        }
    }

    var body: some View {
        if style == .tertiary {
            Button(action: action) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(style.foreground)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
            .disabled(isLoading)
        } else if #available(iOS 26.0, *) {
            Button(action: action) {
                label
                    .frame(height: 40)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .tint(style.tint)
            .foregroundStyle(style.foreground)
            .disabled(isLoading)
            .contentShape(Rectangle())
        } else {
            Button(action: action) {
                label
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(style.tint)
                    .foregroundStyle(style.foreground)
                    .clipShape(Capsule())
            }
            .disabled(isLoading)
            .buttonStyle(.plain)
            .contentShape(Rectangle())
        }
    }

    private var label: some View {
        ZStack {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .tint(style.foreground)
                } else if let iconName = displayIcon {
                    Image(systemName: iconName)
                        .font(.system(size: 16, weight: .medium))
                }
                
                Text(title)
                    .font(.system(size: 16, weight: .medium))
            }
            .frame(maxWidth: .infinity, alignment: .center)

            // Hidden mirrors to ensure text remains perfectly centered regardless of icon presence
            if let iconName = displayIcon {
                HStack {
                    Image(systemName: iconName)
                        .font(.system(size: 16, weight: .medium))
                        .opacity(0)
                    Spacer()
                }
                .padding(.horizontal, 16)

                HStack {
                    Spacer()
                    Image(systemName: iconName)
                        .font(.system(size: 16, weight: .medium))
                        .opacity(0)
                }
                .padding(.horizontal, 16)
            }
        }
    }
    
    private var displayIcon: String? {
        if style == .apple { return "apple.logo" }
        return icon
    }
}

#Preview {
    VStack(spacing: 16) {
        AuthActionButton(title: "Sign in with Apple", style: .apple) {}
        AuthActionButton(title: "Continue with Email", icon: "envelope.fill", style: .secondary) {}
        AuthActionButton(title: "Skip", style: .tertiary) {}
        AuthActionButton(title: "Create Account", style: .primary) {}
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
