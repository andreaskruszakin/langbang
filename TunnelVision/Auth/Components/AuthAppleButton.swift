import SwiftUI

/// Apple sign-in button styled according to Apple HIG.
struct AuthAppleButton: View {
    var isLoading: Bool = false
    let action: () -> Void
    
    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                HStack(spacing: 8) {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.black)
                    } else {
                        Image(systemName: "apple.logo")
                            .font(.system(size: 19))
                            .padding(.bottom, 2)
                    }
                    
                    Text("Sign in with Apple")
                        .font(.system(size: 17, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 40)
            }
            .buttonStyle(.glassProminent)
            .tint(.white)
            .foregroundStyle(.black)
            .disabled(isLoading)
        } else {
            Button(action: action) {
                HStack(spacing: 8) {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.black)
                    } else {
                        Image(systemName: "apple.logo")
                            .font(.system(size: 19))
                            .foregroundStyle(.black)
                            .padding(.bottom, 2) // Slight adjustment for optical centering
                    }
                    
                    Text("Sign in with Apple")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.black)
                }
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: AuthStyles.buttonCornerRadius, style: .continuous))
            }
            .disabled(isLoading)
            .buttonStyle(.plain)
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        AuthAppleButton {}
        AuthAppleButton(isLoading: true) {}
    }
    .padding()
    .background(Color.black)
}
