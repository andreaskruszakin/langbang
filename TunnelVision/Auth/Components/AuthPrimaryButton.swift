import SwiftUI

/// Primary white CTA button for auth screens.
struct AuthPrimaryButton: View {
    let title: String
    var systemImage: String? = nil // Optional SF Symbol name
    var isLoading: Bool = false
    var isDisabled: Bool = false
    let action: () -> Void
    
    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                HStack(spacing: 8) {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.black)
                    }
                    if let systemImage {
                        Image(systemName: systemImage)
                            .fontWeight(.semibold)
                    }
                    Text(title)
                        .font(AuthStyles.buttonFont)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 40)
            }
            .buttonStyle(.glassProminent)
            .tint(isLoading || isDisabled ? .white.opacity(0.5) : .white)
            .foregroundStyle(.black)
            .disabled(isLoading || isDisabled)
        } else {
            Button(action: action) {
                HStack(spacing: 8) {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.black)
                    }
                    if let systemImage {
                        Image(systemName: systemImage)
                            .fontWeight(.semibold)
                            .foregroundStyle(.black)
                    }
                    Text(title)
                        .font(AuthStyles.buttonFont)
                        .foregroundStyle(.black)
                }
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
            }
            .disabled(isLoading || isDisabled)
            .background(Color.white.opacity(isLoading || isDisabled ? 0.5 : 1))
            .clipShape(RoundedRectangle(cornerRadius: AuthStyles.buttonCornerRadius, style: .continuous))
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        AuthPrimaryButton(title: "Create account") {}
        
        AuthPrimaryButton(title: "Signing in…", isLoading: true) {}
        
        AuthPrimaryButton(title: "Continue", isDisabled: true) {}
    }
    .padding()
    .authBackground()
}

