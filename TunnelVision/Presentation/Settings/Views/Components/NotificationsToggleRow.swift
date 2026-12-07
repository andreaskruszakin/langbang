import SwiftUI

// MARK: - Notifications Toggle Row (in-app toggle with OS permission handling)
struct NotificationsToggleRow: View {
    let notificationAuthorizationService: NotificationAuthorizationProviding
    @Binding var isOn: Bool
    let onOpenSettings: () -> Void

    @State private var showDeniedAlert: Bool = false
    @State private var showDisableAlert: Bool = false

    var body: some View {
        SettingsSection(title: "Features") {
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
        Task { @MainActor in
            let status = await notificationAuthorizationService.authorizationStatus()
            switch status {
            case .notDetermined:
                let granted = await notificationAuthorizationService.requestAuthorization(options: [.alert, .badge, .sound])
                isOn = granted
                if !granted {
                    showDeniedAlert = true
                }
            case .denied:
                isOn = false
                showDeniedAlert = true
            case .authorized, .provisional, .ephemeral:
                isOn = true
            @unknown default:
                isOn = false
            }
        }
    }
}

#Preview {
    let factory = MockAppContainer()
    ZStack { 
        AppBackground()
        NotificationsToggleRow(
            notificationAuthorizationService: factory.system.notificationAuthorizationService,
            isOn: .constant(false),
            onOpenSettings: {}
        )
            .padding()
    }
    .preferredColorScheme(.dark)
    .withAppContainer(factory)
}
