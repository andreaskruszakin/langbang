import SwiftUI

// MARK: - Sound Effects Toggle Row
struct SoundEffectsToggleRow: View {
    @Binding var isOn: Bool
    let onToggle: (Bool) -> Void

    var body: some View {
        SettingsSection(title: "AUDIO") {
            ToggleRow(
                icon: "speaker.wave.2.fill",
                title: "Sound effects",
                subtitle: "Play sounds when tapping habit actions",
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
        SoundEffectsToggleRow(isOn: .constant(true), onToggle: { _ in })
            .padding()
    }
    .preferredColorScheme(.dark)
}
