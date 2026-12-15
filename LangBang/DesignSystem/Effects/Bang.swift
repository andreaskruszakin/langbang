import CoreHaptics
import SwiftUI

// The app's rewards. Each one plays once, tied to something the person did, and is felt in the hand
// at the same moment it is seen (sound would come first in a game; LangBang has none). Small for a
// tap, bigger for a save, biggest for a catch, so the size of the reward matches what was earned.
// Reduce Motion keeps the haptics and the colour and drops the flying pieces.

/// Haptic patterns, from the research in Docs/langbang/brand-brainstorm.md. Values are intensity and
/// sharpness from 0 to 1; times are seconds.
enum Haptics {
    private static let engine: CHHapticEngine? = {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics,
              let engine = try? CHHapticEngine() else { return nil }
        engine.isAutoShutdownEnabled = true
        return engine
    }()

    /// Settings' haptics switch. Off, nothing in the app buzzes.
    static var isEnabled = true

    /// A new day counted: four rising taps, then a rumble that fades.
    static func streak() {
        play([.tap(0, 0.35, 0.5), .tap(0.07, 0.5, 0.6), .tap(0.14, 0.7, 0.75), .tap(0.21, 1.0, 0.9),
              .rumble(0.21, 0.45, 0.15, 0.18)])
    }

    /// Starts the haptic engine ahead of a pattern that has to land on an exact frame, so the first
    /// beat isn't late by the engine's start-up time.
    static func warmUp() {
        guard let engine, isEnabled else { return }
        try? engine.start()
    }

    /// The app opening, part one: a swell that builds while the bangs fly in.
    static func flight() {
        play([.rumble(0, 0.25, 0.1, 0.08), .rumble(0.08, 0.45, 0.15, 0.08), .rumble(0.16, 0.7, 0.2, 0.08)])
    }

    /// The app opening, part two, on the frame the bangs meet: the heaviest hit the app has. A sharp
    /// crack and a deep thud at once, a low rumble that dies away, and two aftershocks as they settle.
    static func impact() {
        play([.tap(0, 1.0, 1.0), .tap(0, 1.0, 0.2), .rumble(0, 1.0, 0.05, 0.1), .rumble(0.1, 0.6, 0.05, 0.1),
              .rumble(0.2, 0.3, 0.05, 0.1), .tap(0.12, 0.7, 0.4), .tap(0.26, 0.4, 0.4)])
    }

    /// A crisp tick: a word tapped.
    static func tap() { play([.tap(0, 0.5, 0.7)]) }

    /// EXP landing in the level pill: a light, sharp double tick, smaller than any reward.
    static func exp() { play([.tap(0, 0.4, 0.9), .tap(0.06, 0.25, 0.9)]) }

    /// A new word lands: one hard hit, a short low rumble under it, and a light rebound.
    static func bang() {
        play([.tap(0, 1.0, 0.9), .rumble(0, 0.6, 0.1, 0.08), .tap(0.14, 0.3, 0.5)])
    }

    /// A word reaches the top level: two taps rising, then the hit.
    static func levelTop() {
        play([.tap(0, 0.4, 0.6), .tap(0.09, 0.7, 0.8), .tap(0.2, 1.0, 0.9), .rumble(0.2, 0.5, 0.2, 0.12)])
    }

    /// Onboarding's last button while it is held: a buzz that climbs from 0.2 to full over 1.2
    /// seconds and holds there until `stopRise`. Core Haptics, because the impact generators only
    /// tap.
    static func startRise() {
        stopRise()
        guard let engine, isEnabled else { return }
        do {
            try engine.start()
            let buzz = CHHapticEvent(eventType: .hapticContinuous, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.35),
            ], relativeTime: 0, duration: 4)
            let climb = CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: [
                .init(relativeTime: 0, value: 0.2),
                .init(relativeTime: 1.2, value: 1),
            ], relativeTime: 0)
            let player = try engine.makeAdvancedPlayer(with: CHHapticPattern(events: [buzz], parameterCurves: [climb]))
            try player.start(atTime: CHHapticTimeImmediate)
            rising = player
        } catch {
            rising = nil
        }
    }

    static func stopRise() {
        try? rising?.stop(atTime: CHHapticTimeImmediate)
        rising = nil
    }

    private static var rising: CHHapticAdvancedPatternPlayer?

    /// One beat of a pattern: a tap, or a rumble that lasts `length` seconds.
    enum Beat {
        case tap(TimeInterval, Float, Float)
        case rumble(TimeInterval, Float, Float, TimeInterval)

        var event: CHHapticEvent {
            switch self {
            case let .tap(time, intensity, sharpness):
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
                ], relativeTime: time)
            case let .rumble(time, intensity, sharpness, length):
                CHHapticEvent(eventType: .hapticContinuous, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
                ], relativeTime: time, duration: length)
            }
        }
    }

    static func play(_ beats: [Beat]) {
        guard let engine, isEnabled, !LaunchOptions.current.muted else { return }
        do {
            try engine.start()
            let player = try engine.makePlayer(with: CHHapticPattern(events: beats.map(\.event), parameters: []))
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            // No haptics is never worth an error on screen.
        }
    }
}

/// Glass fragments by default. Legendary cards keep their gold confetti.
struct BangBurst: ViewModifier {
    let trigger: Int
    var pieces = 14
    var reach: CGFloat = 110
    var colours: (Color, Color)?

    @Environment(\.cardsStill) private var reduceMotion
    @State private var bursts: [Int] = []

    func body(content: Content) -> some View {
        content
            .overlay {
                ZStack {
                    ForEach(bursts, id: \.self) { id in
                        if let colours {
                            Burst(seed: id, pieces: pieces, reach: reach, colours: colours)
                        } else {
                            FrostBurst(seed: id, pieces: pieces, reach: reach)
                        }
                    }
                }
                .allowsHitTesting(false)
            }
            .onChange(of: trigger) { _, new in
                guard !reduceMotion else { return }
                bursts.append(new)
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    bursts.removeAll { $0 == new }
                }
            }
    }

    private struct Burst: View {
        let seed: Int
        let pieces: Int
        let reach: CGFloat
        let colours: (Color, Color)
        @State private var fired = false
        @State private var faded = false

        // The pieces fly out fast and hang at full strength, then fade in the last part, so the eye
        // catches the burst before it goes.
        var body: some View {
            ZStack {
                ForEach(0..<pieces, id: \.self) { index in
                    let piece = Piece(index: index, of: pieces, seed: seed, reach: reach, colours: colours)
                    piece.shape
                        .rotationEffect(.degrees(fired ? piece.spin : 0))
                        .scaleEffect(fired ? 1.15 : 0.4)
                        .scaleEffect(faded ? 0.5 : 1)
                        .offset(fired ? piece.end : .zero)
                        .opacity(faded ? 0 : 1)
                }
            }
            .onAppear {
                withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.6)) { fired = true }
                withAnimation(.easeIn(duration: 0.3).delay(0.4)) { faded = true }
            }
        }
    }

    /// One flying piece: a dot, a sliver, or every fourth one a little ¡ or !.
    private struct Piece {
        let end: CGSize
        let spin: Double
        let shape: AnyView

        init(index: Int, of count: Int, seed: Int, reach: CGFloat, colours: (Color, Color)) {
            var rng = SplitMix(seed: UInt64(seed &* 977 &+ index &* 131))
            let angle = (Double(index) / Double(count)) * 2 * .pi + Double.random(in: -0.25...0.25, using: &rng)
            let distance = reach * CGFloat.random(in: 0.55...1.0, using: &rng)
            end = CGSize(width: cos(angle) * distance, height: sin(angle) * distance)
            spin = Double.random(in: -200...200, using: &rng)
            let colour = index % 3 == 0 ? colours.0 : colours.1
            switch index % 4 {
            case 0:
                shape = AnyView(Text(index % 8 == 0 ? "!" : "¡")
                    .font(.system(size: 28, weight: .black))
                    .foregroundStyle(colour))
            case 1:
                shape = AnyView(Capsule().fill(colour).frame(width: 5, height: 16))
            default:
                let size = CGFloat.random(in: 8...13, using: &rng)
                shape = AnyView(Circle().fill(colour).frame(width: size, height: size))
            }
        }
    }
}

/// Break the two strokes into stretched shards on impact. One canvas and one
/// refraction pass serve the whole burst, including the dots that separate in flight.
struct FrostBurst: View {
    let seed: Int
    let pieces: Int
    let reach: CGFloat
    var protectsCaption = false
    @State private var launched = false

    var body: some View {
        KeyframeAnimator(initialValue: CGFloat.zero, trigger: launched) { phase in
            if phase < 1 {
                Canvas { context, size in
                    context.translateBy(x: size.width / 2, y: size.height / 2)
                    var random = SplitMix(seed: UInt64(seed))
                    for i in 0..<pieces {
                        var fragment = context
                        let angle = (CGFloat(i) + .random(in: -0.32...0.32, using: &random)) * 2 * .pi / CGFloat(pieces)
                        let t = min(1, phase * CGFloat.random(in: 1...1.38, using: &random))
                        let travel = 1 - pow(1 - t, 4)
                        let radius = reach * CGFloat.random(in: 0.65...1, using: &random) * travel
                        let dx = cos(angle) * radius
                        let dy = sin(angle) * radius + reach * (0.21 * t * t - 0.16 * t)
                        let spin = CGFloat.random(in: -2...2, using: &random)
                        let scale = CGFloat.random(in: 0.027...0.056, using: &random)
                        if protectsCaption && dy > 64 && abs(dx) < 94 { continue }
                        fragment.opacity = min(1, (1 - t) * 2.6)
                        fragment.translateBy(x: dx, y: dy)
                        fragment.rotate(by: .radians(angle + .pi / 2 + spin * t))
                        fragment.scaleBy(x: scale * (0.95 + 0.6 * t), y: scale * (2.4 - 1.7 * travel + 0.43 * t))
                        fragment.translateBy(x: -436, y: -512)
                        if i % 4 != 0 { fragment.fill(BangArt.bar, with: .color(.white)) }
                        if i % 4 == 0 || i % 3 != 0 {
                            fragment.translateBy(x: 62 * spin * t, y: 140 * t)
                            fragment.fill(BangArt.dot, with: .color(.white))
                        }
                    }
                }
                .refractedMark(phase: phase)
            }
        } keyframes: { _ in
            LinearKeyframe(1, duration: 0.88)
        }
        .frame(width: reach * 2 + 64, height: reach * 2 + 64)
        .onAppear { launched = true }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A deterministic random source, so a burst looks the same in a screenshot as in the hand.
private struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// The screen's edges flush oxblood to red and fade, once per change of `trigger`. Kept for the
/// catch, the biggest reward, so it never becomes wallpaper.
struct HeatFlash: ViewModifier {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var heat: Double = 0

    func body(content: Content) -> some View {
        content
            .overlay {
                RadialGradient(stops: [.init(color: .clear, location: 0.45),
                                       .init(color: LBColor.accent.opacity(0.55), location: 0.85),
                                       .init(color: LBColor.oxblood.opacity(0.9), location: 1)],
                               center: .center, startRadius: 0, endRadius: 520)
                    .opacity(heat)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
            .onChange(of: trigger) {
                withAnimation(.easeOut(duration: reduceMotion ? 0.2 : 0.09)) { heat = 1 }
                Task {
                    try? await Task.sleep(for: .milliseconds(160))
                    withAnimation(.easeOut(duration: 0.6)) { heat = 0 }
                }
            }
    }
}

extension View {
    /// The sticker fragments and the Like mark share the same split and sampling bounds.
    nonisolated func refractedMark(phase: CGFloat, scale: CGFloat = 1, inverted: Bool = false) -> some View {
        layerEffect(ShaderLibrary.frostFragments(.float(phase), .float(scale), .float(inverted ? 1 : 0)),
                    maxSampleOffset: CGSize(width: 5 * scale, height: 6 * scale))
    }

    func bangBurst(trigger: Int, pieces: Int = 14, reach: CGFloat = 110,
                   colours: (Color, Color)? = nil) -> some View {
        modifier(BangBurst(trigger: trigger, pieces: pieces, reach: reach, colours: colours))
    }

    func heatFlash(trigger: Int) -> some View { modifier(HeatFlash(trigger: trigger)) }
}
