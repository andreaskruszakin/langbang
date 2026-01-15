import SwiftUI
import UserNotifications

// MARK: - Notifications Toggle Row (in-app toggle with OS permission handling)
struct NotificationsToggleRow: View {
    @Binding var isOn: Bool
    let onOpenSettings: () -> Void

    @State private var showDeniedAlert: Bool = false
    @State private var showDisableAlert: Bool = false

    var body: some View {
        SettingsSection(title: "FEATURES") {
            ToggleRow(
                icon: "bell.fill",
                title: "Notifications",
                isOn: Binding(
                    get: { isOn },
                    set: { newVal in
                        if newVal {
                            requestNotificationPermission()
                        } else {
                            showDisableAlert = true
                        }
                    }
                ),
                showBackground: false
            )
        }
        .alert("Notifications", isPresented: $showDeniedAlert) {
            Button("OK", role: .cancel) {}
            Button("Open Settings") { onOpenSettings() }
        } message: {
            Text("Notifications are disabled. Please enable them in iOS Settings > Notifications.")
        }
        .alert("Notifications", isPresented: $showDisableAlert) {
            Button("OK", role: .cancel) {}
            Button("Open Settings") { onOpenSettings() }
        } message: {
            Text("To change notification permissions, use iOS Settings > Notifications.")
        }
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                switch settings.authorizationStatus {
                case .notDetermined:
                    // First time: request permission
                    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
                        DispatchQueue.main.async {
                            isOn = granted
                            if !granted {
                                showDeniedAlert = true
                            }
                        }
                    }
                case .denied:
                    // Previously denied: must go to Settings
                    isOn = false
                    showDeniedAlert = true
                case .authorized, .provisional, .ephemeral:
                    // Already authorized
                    isOn = true
                @unknown default:
                    isOn = false
                }
            }
        }
    }
}

#Preview {
    ZStack { AppBackground()
        NotificationsToggleRow(isOn: .constant(false), onOpenSettings: {})
            .padding()
    }.preferredColorScheme(.dark)
}
