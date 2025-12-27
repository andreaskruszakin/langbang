import SwiftUI

/// Secondary dark button with optional icon (e.g., Apple sign-in).
struct AuthSecondaryButton: View {
    let title: String
    var systemImage: String? = nil
    var isLoading: Bool = false
    let action: () -> Void
    
    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                HStack(spacing: 6) {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.white)
                    } else if let systemImage {
                        Image(systemName: systemImage)
                            .font(.system(size: 17))
                    }
                    Text(title)
                        .font(AuthStyles.buttonFont)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 40)
            }
            .buttonStyle(.glassProminent)
            .tint(Color.white.opacity(0.15))
            .foregroundStyle(.white)
            .disabled(isLoading)
        } else {
            Button(action: action) {
                HStack(spacing: 6) {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.white)
                    } else if let systemImage {
                        Image(systemName: systemImage)
                            .font(.system(size: 17))
                            .foregroundStyle(.white)
                            .frame(width: 20, height: 20)
                    }
                    Text(title)
                        .font(AuthStyles.buttonFont)
                        .foregroundStyle(.white)
                }
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
            }
            .disabled(isLoading)
            .background(AuthStyles.darkButtonBackground)
            .clipShape(RoundedRectangle(cornerRadius: AuthStyles.buttonCornerRadius, style: .continuous))
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        AuthSecondaryButton(
            title: "Sign Up With Apple",
            systemImage: "apple.logo"
        ) {}
        
        AuthSecondaryButton(
            title: "Continue With Apple",
            systemImage: "apple.logo",
            isLoading: true
        ) {}
        
        AuthSecondaryButton(title: "Skip for now") {}
    }
    .padding()
    .authBackground()
}

