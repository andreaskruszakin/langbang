import UIKit

/// Onboarding's haptics, one per kind of moment (ONBOARDING.md, "Haptics"). The seventh, Rise, is
/// a held buzz and lives in `Haptics.startRise`. All of them stay silent with Settings' haptics
/// switch off. No sound.
enum OnboardHaptic {
    /// A pick, back, tapping Bang: one light tap.
    case tick
    /// Every main button: two taps 70 ms apart, soft then firm.
    case baBang
    /// A right answer: three rising taps.
    case yes
    /// A miss, a sleeping button, something that is not ready yet: two dull taps.
    case nope
    /// A card lands, the banner lands, the number stops, the card flips: one heavy tap.
    case thud
    /// Each line on Building: one faint tap.
    case roll

    func play() {
        guard Haptics.isEnabled else { return }
        switch self {
        case .tick:
            UISelectionFeedbackGenerator().selectionChanged()
        case .baBang:
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            Task {
                try? await Task.sleep(for: .milliseconds(70))
                guard Haptics.isEnabled else { return }
                UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
            }
        case .yes:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .nope:
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case .thud:
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .roll:
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.4)
        }
    }
}
