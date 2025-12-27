import SwiftUI
import FamilyControls

/// Screen Time permission request screen - shown after stacking results.
struct ScreenTimePermissionView: View {
    var onComplete: () -> Void
    var onSkip: (() -> Void)?
    var selectedVision: String? = nil
    
    @State private var isRequesting = false
    @State private var authorizationCenter = AuthorizationCenter.shared
    
    private var bodyText: String {
        if let vision = selectedVision {
            return "To block distractions when you work on \(vision) habits, Tunnelvision needs your permission."
        } else {
            return "To block distractions during sessions, Tunnelvision needs your permission."
        }
    }
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Main content
                VStack(spacing: 8) {
                    // Headline
                    Text("Connect Tunnelvision to Screen Time, Securely.")
                        .font(.title.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .padding(.top, 80)
                    
                    // Body text
                    Text(bodyText)
                        .font(.body)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                    
                    Spacer()
                    
                    // Illustration - fake dialog box
                    dialogIllustration
                        .padding(.horizontal, 40)
                    
                    Spacer()
                }
                
                // Bottom section
                VStack(spacing: 16) {
                    // Privacy assurance
                    Text("Your information is protected by Apple and will stay 100% on your phone.")
                        .font(.footnote)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                    
                    // Continue button
                    ctaButton
                        .padding(.horizontal, 24)
                }
                .padding(.bottom, 40)
            }
            
            // Skip button
            Button {
                onSkip?() ?? onComplete()
            } label: {
                Text("Skip")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.gray)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
            }
            .padding(.top, 16)
            .padding(.trailing, 16)
        }
    }
    
    // MARK: - Dialog Illustration
    
    private var dialogIllustration: some View {
        ZStack {
            // Dialog box
            VStack(spacing: 12) {
                // Title
                Text("\"Tunnelvision\" Would Like to Access Screen Time")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                
                // Description
                Text("Providing \"Tunnelvision\" access to Screen Time may allow it to see your activity data, restrict content, and limit the usage of apps and websites.")
                    .font(.caption)
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.center)
                
                // Divider
                Divider()
                    .background(Color.gray.opacity(0.3))
                
                // Buttons row
                HStack(spacing: 0) {
                    Text("Continue")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.blue)
                        .frame(maxWidth: .infinity)
                    
                    Divider()
                        .frame(height: 20)
                        .background(Color.gray.opacity(0.3))
                    
                    Text("Don't allow")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.blue)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(white: 0.15))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.blue.opacity(0.6), lineWidth: 2)
            )
            .shadow(color: .blue.opacity(0.4), radius: 20, x: 0, y: 0)
            
            // Hand tap icon pointing to Continue
            Image(systemName: "hand.point.up.left.fill")
                .font(.system(size: 40))
                .foregroundStyle(.blue)
                .offset(x: -60, y: 88)
        }
    }
    
    // MARK: - CTA Button
    
    @ViewBuilder
    private var ctaButton: some View {
        if #available(iOS 26.0, *) {
            Button(action: requestAuthorization) {
                HStack(spacing: 8) {
                    if isRequesting {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .black))
                            .scaleEffect(0.8)
                    }
                    Text("Continue")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.black)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .buttonStyle(.glassProminent)
            .tint(.white)
            .disabled(isRequesting)
        } else {
            Button(action: requestAuthorization) {
                HStack(spacing: 8) {
                    if isRequesting {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .black))
                            .scaleEffect(0.8)
                    }
                    Text("Continue")
                        .font(.headline.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(.black)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.white)
                )
            }
            .buttonStyle(.plain)
            .clipShape(Capsule(style: .continuous))
            .disabled(isRequesting)
        }
    }
    
    // MARK: - Actions
    
    private func requestAuthorization() {
        isRequesting = true
        
        Task {
            do {
                try await authorizationCenter.requestAuthorization(for: .individual)
                await MainActor.run {
                    isRequesting = false
                    onComplete()
                }
            } catch {
                // User denied or error - still proceed
                await MainActor.run {
                    isRequesting = false
                    onComplete()
                }
            }
        }
    }
}

#Preview {
    ScreenTimePermissionView(onComplete: {}, onSkip: {})
        .preferredColorScheme(.dark)
}
