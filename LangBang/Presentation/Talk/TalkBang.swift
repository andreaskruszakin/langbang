import SwiftUI

/// Bang as a character: the icon's two glass bangs, drawn by `TalkBang.metal`, in place of the orb.
/// Behind `-talkBang` while it is a prototype; `TalkView` keeps the orb otherwise.
///
/// - Idle: it breathes and sways, dim, mostly dark glass.
/// - Listening: it leans in, the ¡ dot nods toward its bar, and the rim catches light with your voice.
/// - Speaking: the bars squash and stretch and bounce apart on loud syllables, and the ! dot opens
///   tall like a mouth. The glass lights red from inside with Bang's voice.
///
/// `level` arrives in steps (one per audio chunk). A loose spring turns each step into a wobble.
/// Reduce Motion holds the shape still and lets only the light follow the voice.
struct TalkBang: View {
    enum Mood: Equatable { case idle, listening, speaking }

    let mood: Mood
    let level: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        // Full frame rate only while a call is live; at rest the breathing is slow enough for 30.
        TimelineView(.animation(minimumInterval: mood == .idle ? 1.0 / 30 : nil, paused: reduceMotion && mood == .idle)) { context in
            halo
                .modifier(BangGlass(
                    time: context.date.timeIntervalSince(start).truncatingRemainder(dividingBy: 3600),
                    level: level,
                    listen: mood == .listening ? 1 : 0,
                    speak: mood == .speaking ? 1 : 0,
                    heat: heat,
                    motion: reduceMotion ? 0 : 1))
        }
        .animation(.spring(response: 0.2, dampingFraction: 0.32), value: level)
        .animation(.spring(response: 0.45, dampingFraction: 0.72), value: mood)
    }

    /// What sits behind the glass and gets bent by it: a soft dark-red light.
    private var halo: some View {
        RadialGradient(
            colors: [LBColor.oxblood.opacity(0.95), LBColor.oxblood.opacity(0.35), .clear],
            center: .center, startRadius: 10, endRadius: 130)
    }

    /// Red stays low until Bang speaks, so the colour still means something on this screen.
    private var heat: Double {
        switch mood {
        case .idle: 0.2
        case .listening: 0.32
        case .speaking: 0.55 + level * 0.45
        }
    }
}

/// Hands the character's state to the shader. Animatable, so a spring on `level` or a change of
/// mood is interpolated frame by frame instead of jumping.
private struct BangGlass: ViewModifier, Animatable {
    var time: Double
    var level: Double
    var listen: Double
    var speak: Double
    var heat: Double
    var motion: Double

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<Double, Double>> {
        get { AnimatablePair(AnimatablePair(level, listen), AnimatablePair(speak, heat)) }
        set {
            level = newValue.first.first
            listen = newValue.first.second
            speak = newValue.second.first
            heat = newValue.second.second
        }
    }

    func body(content: Content) -> some View {
        content.visualEffect { [time, level, listen, speak, heat, motion] view, proxy in
            view.layerEffect(
                ShaderLibrary.talkBang(
                    .float2(proxy.size),
                    .float(time),
                    .float(max(0, level)),
                    .float(listen),
                    .float(speak),
                    .float(heat),
                    .float(motion)),
                maxSampleOffset: CGSize(width: 16, height: 16))
        }
    }
}

/// Plays the bang without a call, for stills and recordings. `-talkBang demo` loops idle,
/// listening and speaking; `-talkBang idle|listening|speaking` holds one. Loudness comes in
/// syllable-sized steps at about the rate audio chunks arrive, from a fixed seed so takes match.
@Observable
final class TalkBangDemo {
    private(set) var mood: TalkBang.Mood
    private(set) var level: Double = 0
    private let loops: Bool
    private var random = SeededRandom(seed: 7)

    /// Nil unless the launch option asks for a demo.
    init?(option: String?) {
        switch option {
        case "demo": mood = .idle; loops = true
        case "idle": mood = .idle; loops = false
        case "listening": mood = .listening; loops = false
        case "speaking": mood = .speaking; loops = false
        default: return nil
        }
    }

    /// Runs until the task is cancelled.
    func run() async {
        let script: [(TalkBang.Mood, Double)] = [(.idle, 3), (.listening, 4), (.speaking, 5)]
        var index = 0
        while !Task.isCancelled {
            let (mood, seconds) = loops ? script[index % script.count] : (self.mood, 3600)
            self.mood = mood
            await speak(for: seconds, loud: mood == .speaking ? 0.95 : 0.7, quiet: mood == .idle)
            index += 1
        }
    }

    /// Words of two to four syllables with short gaps between them.
    private func speak(for seconds: Double, loud: Double, quiet: Bool) async {
        let end = Date.now.addingTimeInterval(seconds)
        while Date.now < end, !Task.isCancelled {
            if quiet {
                level = 0
                try? await Task.sleep(for: .milliseconds(200))
                continue
            }
            for _ in 0..<random.int(in: 2...4) {
                level = random.double(in: 0.45...loud)
                try? await Task.sleep(for: .milliseconds(random.int(in: 90...150)))
                level = random.double(in: 0.1...0.3)
                try? await Task.sleep(for: .milliseconds(random.int(in: 40...80)))
            }
            level = 0
            try? await Task.sleep(for: .milliseconds(random.int(in: 160...320)))
        }
    }
}

/// A tiny repeatable random source, so two recordings of the demo move the same way.
private struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }

    mutating func double(in range: ClosedRange<Double>) -> Double {
        range.lowerBound + next() * (range.upperBound - range.lowerBound)
    }

    mutating func int(in range: ClosedRange<Int>) -> Int {
        range.lowerBound + Int(next() * Double(range.count)) % range.count
    }
}
