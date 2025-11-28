import SwiftUI
import UserNotifications

/// Final onboarding step: Request notification permission.
struct NotificationPermissionView: View {
    @EnvironmentObject private var authManager: AuthFlowManager

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                Text("TUNNELVISION")
                    .font(AuthStyles.titleFont)
                    .foregroundStyle(.white)
                    .padding(.top, 50)

                Spacer()

                iconSection

                Spacer()

                ctaButton
            }
            .padding(.bottom, 20)
        }
    }

    // MARK: - Icon Section

    private var iconSection: some View {
        VStack(spacing: 40) {
            Image(systemName: "bell.fill")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 80, height: 80)
                .foregroundStyle(.white)

            VStack(spacing: 16) {
                Text("Turn on reminders. Stay on track.")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)

                Text("Get reminded to stay on track, check in, and back your crew.")
                    .font(AuthStyles.bodyFont)
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 36)
            }
        }
    }

    // MARK: - CTA Button

    private var ctaButton: some View {
        AuthPrimaryButton(title: "Turn on notifications") {
            requestNotificationPermission()
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 20)
    }

    // MARK: - Actions

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in
            DispatchQueue.main.async {
                authManager.completeProfileCreation()
            }
        }
    }
}

#Preview {
    NotificationPermissionView()
        .environmentObject(AuthFlowManager.shared)
}

