import SwiftUI

/// Screen Time permission request screen - shown after stacking results.
struct ScreenTimePermissionView: View {
    var onComplete: () -> Void
    var onSkip: (() -> Void)?
    var selectedVision: String? = nil
    let authorizationService: ScreenTimeAuthorizationServiceProtocol
    
    @State private var isRequesting = false
    
    private var bodyText: String {
        if let vision = selectedVision {
            return "To block distractions when you work on \(vision) habits, TunnelVision needs Screen Time access."
        } else {
            return "To block distractions during sessions, TunnelVision needs Screen Time access."
        }
    }
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            AppBackground()
            
            VStack(spacing: 0) {
                // Main content
                VStack(spacing: 12) {
                    // Headline
                    Text("Allow Screen Time Access")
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
                    
                    permissionInfoCard
                        .padding(.horizontal, 24)
                    
                    Spacer()
                }
                
                // Bottom section
                VStack(spacing: 16) {
                    // Privacy assurance
                    Text("You can change this later in Settings.")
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
            ActionButton(title: "Skip", style: .tertiary) {
                onSkip?() ?? onComplete()
            }
            .padding(.top, 16)
            .padding(.trailing, 8)
        }
    }
    
    // MARK: - Permission Info Card

    private var permissionInfoCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("We only use Screen Time to block apps you choose.", systemImage: "checkmark.circle.fill")
            Label("Apple handles the system permission prompt.", systemImage: "checkmark.circle.fill")
            Label("If you skip now, you can enable it later.", systemImage: "checkmark.circle.fill")
        }
        .font(.footnote)
        .foregroundStyle(.gray)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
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
                try await authorizationService.requestAuthorization()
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
    ScreenTimePermissionView(
        onComplete: {},
        onSkip: {},
        authorizationService: PreviewScreenTimeAuthorizationService()
    )
        .preferredColorScheme(.dark)
}

private struct PreviewScreenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol {
    var authorizationStatus: ScreenTimeAuthorizationStatus { .notDetermined }

    func requestAuthorization() async throws {}
}
