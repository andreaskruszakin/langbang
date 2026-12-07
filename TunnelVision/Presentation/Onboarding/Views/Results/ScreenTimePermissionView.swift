import SwiftUI
import UIKit

/// Screen Time permission request screen shown before sign up.
struct ScreenTimePermissionView: View {
    var onComplete: () -> Void
    let requestAuthorization: () async -> Bool

    @State private var isRequesting = false
    @State private var showPermissionAlert = false
    private let isRunningPreview = ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"

    var body: some View {
        ZStack {
            FluidAuroraBackground()

            VStack(spacing: 0) {
                Spacer(minLength: 36)

                heroVisual
                    .padding(.top, 28)

                Spacer(minLength: 36)

                VStack(spacing: 28) {
                    Text("Allow Tunnelvision to access screen time and block apps")
                        .font(.title.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 28)

                Spacer()

                VStack(spacing: 18) {
                    privacyRow
                        .padding(.horizontal, 28)

                    ctaButton
                        .padding(.horizontal, 24)
                }
                .padding(.bottom, 40)
            }
        }
        // Saying no to Screen Time used to end onboarding here, before sign-up, with no way on.
        // Habits work without it, so the person can carry on and turn blocking on later.
        .alert("Screen Time is off", isPresented: $showPermissionAlert) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                }
            }
            Button("Continue without blocking") { onComplete() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Without Screen Time access TunnelVision can track your habits but can't block apps. You can turn it on later in Settings.")
        }
    }

    private var heroVisual: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color(white: 0.24))
                .frame(width: 102, height: 102)
                .overlay {
                    Image(systemName: "hourglass")
                        .font(.system(size: 64, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .offset(x: -22, y: 22)

            Image("Icon-iOS-Default-1024x1024")
                .resizable()
                .scaledToFit()
                .frame(width: 102, height: 102)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .shadow(color: .black.opacity(0.24), radius: 18, x: 0, y: 10)
                .rotationEffect(.degrees(-8))
                .offset(x: 40, y: -24)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 150)
    }

    private var privacyRow: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "checkmark.shield.fill")
                .font(.title3.weight(.bold))
                .foregroundStyle(Color.white.opacity(0.28))
                .frame(width: 22, height: 22)
                .padding(.top, 2)

            Text("Apple secures your data so it stays private and never leaves your phone.")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white.opacity(0.86))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var ctaButton: some View {
        if #available(iOS 26.0, *) {
            Button(action: performAuthorizationRequest) {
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
                .padding(.vertical, 11)
            }
            .buttonStyle(.glassProminent)
            .tint(.white)
            .disabled(isRequesting)
        } else {
            Button(action: performAuthorizationRequest) {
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
                .padding(.vertical, 11)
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

    private func performAuthorizationRequest() {
        if isRunningPreview {
            onComplete()
            return
        }

        isRequesting = true

        Task {
            let granted = await requestAuthorization()
            await MainActor.run {
                isRequesting = false
                if granted {
                    onComplete()
                } else {
                    showPermissionAlert = true
                }
            }
        }
    }
}

#Preview {
    ScreenTimePermissionView(
        onComplete: {},
        requestAuthorization: { true }
    )
    .preferredColorScheme(.dark)
}
