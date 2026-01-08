import SwiftUI

// MARK: - Habit Privacy Toggle Row
struct HabitPrivacyToggleRow: View {
    @Binding var isOn: Bool
    let onToggle: (Bool) -> Void

    var body: some View {
        SettingsSection(title: "PRIVACY") {
            HStack {
                Image(systemName: "lock.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(.white)
                    .frame(width: 36)
                Text("Show habits on my public profile")
                    .font(.system(size: 18))
                    .foregroundStyle(.white)
                Spacer()
                Toggle("", isOn: Binding(
                    get: { isOn },
                    set: { newVal in
                        onToggle(newVal)
                    }
                ))
                .labelsHidden()
                .tint(.green)
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 20)
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        HabitPrivacyToggleRow(isOn: .constant(true), onToggle: { _ in })
            .padding()
    }
    .preferredColorScheme(.dark)
}

