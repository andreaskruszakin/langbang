import SwiftUI

// MARK: - Habit Privacy Toggle Row
struct HabitPrivacyToggleRow: View {
    @Binding var isOn: Bool
    let onToggle: (Bool) -> Void

    var body: some View {
        SettingsSection(title: "PRIVACY") {
            ToggleRow(
                icon: "lock.fill",
                title: "Show habits on my public profile",
                isOn: $isOn,
                showBackground: false,
                onChange: onToggle
            )
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        HabitPrivacyToggleRow(isOn: .constant(true), onToggle: { _ in })
            .padding()
    }
    .preferredColorScheme(.dark)
}

