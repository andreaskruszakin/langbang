import SwiftUI

// MARK: - Notifications Toggle Row (OS permission flow)
struct NotificationsToggleRow: View {
    @Binding var isOn: Bool
    let onRequestAuth: () -> Void
    let onOpenSettings: () -> Void

    @State private var showDeniedAlert: Bool = false

    var body: some View {
        SettingsSection(title: "FEATURES") {
            HStack {
                Image(systemName: "bell.fill").font(.system(size: 22)).foregroundStyle(.white).frame(width: 36)
                Text("Notifications").font(.system(size: 18)).foregroundStyle(.white)
                Spacer()
                Toggle("", isOn: Binding(
                    get: { isOn },
                    set: { newVal in
                        if newVal { onRequestAuth() } else { showDeniedAlert = true }
                    }
                )).labelsHidden()
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 20)
        }
        .alert("Notifications", isPresented: $showDeniedAlert) {
            Button("OK", role: .cancel) {}
            Button("Open Settings") { onOpenSettings() }
        } message: {
            Text("To change notification permissions, use iOS Settings > Notifications.")
        }
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea()
        NotificationsToggleRow(isOn: .constant(false), onRequestAuth: {}, onOpenSettings: {})
            .padding()
    }.preferredColorScheme(.dark)
}


