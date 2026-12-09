/// Onboarding's haptics, one per kind of moment (ONBOARDING.md, "Haptics"). The seventh, Rise, is
/// a held buzz and lives in `Haptics.startRise`. All of them stay silent with Settings' haptics
/// switch off. No sound.
///
/// They play through Core Haptics, the way the feed's do. The UIKit feedback generators they used
/// at first were too faint to notice, the selection tick most of all, and the iPhone's System
/// Haptics setting can silence them. Each one is also written to the trace UI tests read, as
/// `ob-<name>`.
enum OnboardHaptic: String {
    /// A pick, back, tapping Bang: one crisp tap.
    case tick
    /// Every main button: two taps 70 ms apart, soft then firm.
    case baBang
    /// A right answer: three rising taps.
    case yes
    /// A miss, a sleeping button, something that is not ready yet: two dull taps.
    case nope
    /// A card lands, the banner lands, the number stops, the card flips: one heavy hit.
    case thud
    /// Each line on Building, each row on How it works: one light tap.
    case roll

    func play() {
        CardHapticTrace.shared.mark("ob-\(rawValue)")
        Haptics.play(beats)
    }

    /// Intensity and sharpness from 0 to 1, times in seconds.
    private var beats: [Haptics.Beat] {
        switch self {
        case .tick: [.tap(0, 0.6, 0.85)]
        case .baBang: [.tap(0, 0.55, 0.3), .tap(0.07, 1, 0.75)]
        case .yes: [.tap(0, 0.55, 0.6), .tap(0.08, 0.75, 0.75), .tap(0.16, 1, 0.9)]
        case .nope: [.tap(0, 0.85, 0.1), .tap(0.13, 0.65, 0.1)]
        case .thud: [.tap(0, 1, 0.35), .rumble(0, 0.7, 0.1, 0.12)]
        case .roll: [.tap(0, 0.4, 0.55)]
        }
    }
}
