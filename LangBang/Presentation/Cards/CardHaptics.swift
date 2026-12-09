import CoreHaptics
import Observation
import SwiftUI
import UIKit

/// The word cards' five haptics (CARDS.md, "Haptics"), played through the app's haptics switch like
/// every other buzz. Each one is also written to `CardHapticTrace`, which UI tests read to know which
/// fired, since no test can feel them.
enum CardHaptic: String {
    /// A card flies in: a short buzz that fades over the flight.
    case whoosh
    /// A card's face comes round.
    case thud
    /// A card charges up, face down, before it changes status: a buzz that climbs.
    case rise
    /// A card going onto its back, a card leaving, each card of a hand.
    case tick
    /// A right answer, and a card going Legendary.
    case yes

    func play() {
        CardHapticTrace.shared.record(self)
        guard Haptics.isEnabled, !LaunchOptions.current.muted else { return }
        switch self {
        case .whoosh: Self.buzz(from: 0.5, to: 0, over: LBCard.Time.flight)
        case .thud: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .rise: Self.buzz(from: 0.2, to: 0.8, over: LBCard.Time.chargeTurn - LBCard.Time.charge)
        case .tick: UISelectionFeedbackGenerator().selectionChanged()
        case .yes: UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    private static let engine: CHHapticEngine? = {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics,
              let engine = try? CHHapticEngine() else { return nil }
        engine.isAutoShutdownEnabled = true
        return engine
    }()

    /// One continuous buzz whose strength runs from `from` to `to`, for the whoosh and the rise.
    private static func buzz(from: Float, to: Float, over seconds: Double) {
        guard let engine else { return }
        do {
            try engine.start()
            let buzz = CHHapticEvent(eventType: .hapticContinuous, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.3),
            ], relativeTime: 0, duration: seconds)
            let curve = CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: [
                .init(relativeTime: 0, value: from),
                .init(relativeTime: seconds, value: to),
            ], relativeTime: 0)
            let player = try engine.makeAdvancedPlayer(with: CHHapticPattern(events: [buzz], parameterCurves: [curve]))
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            // No haptics is never worth an error on screen.
        }
    }
}

/// The card haptics fired since launch, in order, each with the milliseconds since the first entry,
/// and two marks a large card leaves as it is dealt: `landed` and `faceUp`. `-traceHaptics` puts them
/// on screen as one hidden line, `haptic-trace`, such as "whoosh@0 landed@560 thud@858 faceUp@1270",
/// for the UI tests: a test can't watch a 700ms turn, but it can read its timing.
@Observable
final class CardHapticTrace {
    static let shared = CardHapticTrace()
    private(set) var fired: [(name: String, at: Int)] = []
    @ObservationIgnored private var start: Date?

    func record(_ haptic: CardHaptic) { mark(haptic.rawValue) }

    func mark(_ name: String) {
        guard LaunchOptions.current.traceHaptics else { return }
        let start = start ?? .now
        self.start = start
        fired.append((name, Int(Date.now.timeIntervalSince(start) * 1000)))
    }
}

/// The trace as an element a UI test can read and a person can't see.
struct CardHapticTraceView: View {
    private let trace = CardHapticTrace.shared

    var body: some View {
        if LaunchOptions.current.traceHaptics {
            let line = trace.fired.map { "\($0.name)@\($0.at)" }.joined(separator: " ")
            Text(line.isEmpty ? "none" : line)
                .font(.system(size: 1))
                .opacity(0.01)
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)
                .accessibilityIdentifier("haptic-trace")
        }
    }
}

extension EnvironmentValues {
    /// The word cards play still: no flight, spin, sway or burst. Reduce Motion, or `-reduceMotion`
    /// for the UI tests, sets it at the app's root.
    @Entry var cardsStill = false
}

/// Reads the phone's Reduce Motion once at the root and hands the cards their own switch, so a UI
/// test can turn it on with a launch argument.
struct CardsStillFromSystem: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.environment(\.cardsStill, reduceMotion || LaunchOptions.current.reduceMotion)
    }
}
