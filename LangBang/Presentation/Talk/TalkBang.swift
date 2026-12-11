import SwiftUI

/// Bang as a character: the icon's two glass bangs, drawn by `TalkBang.metal`.
///
/// - Idle: it breathes and sways, dim, mostly dark glass.
/// - Listening: it leans in, the ¡ dot nods toward its bar, and the rim catches light with your voice.
/// - Speaking: the bars squash and stretch and bounce apart on loud syllables, and the ! dot is the
///   mouth: it takes the shape of each vowel Bang says. Without alignment it opens with loudness
///   alone. The glass lights red from inside with Bang's voice.
///
/// While listening, `level` arrives in steps (one per mic chunk) and a loose spring turns each step
/// into a wobble. While speaking, `voice` is read every frame, so the mouth and the bars follow what
/// is coming out of the speaker, not when the audio arrived.
/// Reduce Motion holds the shape still and lets only the light follow the voice.
struct TalkBang: View {
    enum Mood: Equatable { case idle, listening, speaking }

    let mood: Mood
    /// The learner's voice, 0...1, while listening.
    let level: Double
    /// Bang's voice right now, while speaking.
    let voice: () -> LipSync.Sample?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        // Full frame rate only while a call is live; at rest the breathing is slow enough for 30.
        TimelineView(.animation(minimumInterval: mood == .idle ? 1.0 / 30 : nil, paused: reduceMotion && mood == .idle)) { context in
            let heard = mood == .speaking ? voice() : nil
            let loudness = heard?.level ?? level
            halo
                .modifier(BangGlass(
                    time: context.date.timeIntervalSince(start).truncatingRemainder(dividingBy: 3600),
                    level: loudness,
                    listen: mood == .listening ? 1 : 0,
                    speak: mood == .speaking ? 1 : 0,
                    heat: heat(loudness),
                    motion: reduceMotion ? 0 : 1,
                    mouth: mouth(heard)))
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

    /// The ! dot's width and height as multiples of its round rest size. Vowels give the shape and
    /// loudness how far it opens, so a quiet "a" is still an "a", only smaller.
    private func mouth(_ heard: LipSync.Sample?) -> SIMD2<Double> {
        guard let heard else { return [1, 1] }
        let open = min(1, heard.level)
        guard let frame = heard.frame else { return [1 - 0.10 * open, 1 + 0.42 * open] }
        let eased = frame.progress * (2 - frame.progress)
        let shape = Self.shape(frame.from) * (1 - eased) + Self.shape(frame.to) * eased
        return 1 + (shape - 1) * (0.6 + 0.4 * open)
    }

    /// Wide for i and e, tall for a and o, small and round for u, pressed flat for closed lips.
    private static func shape(_ mouth: LipSync.Mouth) -> SIMD2<Double> {
        switch mouth {
        case .rest: [1, 1]
        case .closed: [1.12, 0.74]
        case .a: [1.04, 1.46]
        case .i: [1.24, 0.82]
        case .u: [0.80, 0.98]
        case .e: [1.14, 1.12]
        case .o: [0.90, 1.34]
        }
    }

    /// Red stays low until Bang speaks, so the colour still means something on this screen.
    private func heat(_ loudness: Double) -> Double {
        switch mood {
        case .idle: 0.2
        case .listening: 0.32
        case .speaking: 0.55 + loudness * 0.45
        }
    }
}

/// Hands the character's state to the shader. Animatable, so a spring on `level` or a change of
/// mood is interpolated frame by frame instead of jumping.
///
/// The last five values have Talk's defaults, so Talk draws exactly as before. Onboarding's Hello
/// sets the light-ground path and its own place: Bang over the drifting word pills, which bend as
/// they pass through him.
struct BangGlass: ViewModifier, Animatable {
    var time: Double
    var level: Double
    var listen: Double
    var speak: Double
    var heat: Double
    var motion: Double
    /// Already timed per frame, so it isn't animated again.
    var mouth: SIMD2<Double>
    /// How far the glass bends what is behind it.
    var bend: Double = 14
    /// How much of what is behind shows through, 0...1.
    var through: Double = 0.28
    /// 1 on a light ground (paper), 0 on Talk's black.
    var light: Double = 0
    /// Where Bang stands and how tall a box he is drawn in, in points. Nil is the middle of the
    /// view and its full height.
    var centre: CGPoint?
    var box: CGFloat?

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
        content.visualEffect { [time, level, listen, speak, heat, motion, mouth, bend, through, light, centre, box] view, proxy in
            // Talk keeps its 16; the light path bends further, up to four times `bend` at the rim.
            let reach = light > 0 ? bend * 4 : 16
            return view.layerEffect(
                ShaderLibrary.talkBang(
                    .float2(proxy.size),
                    .float(time),
                    .float(max(0, level)),
                    .float(listen),
                    .float(speak),
                    .float(heat),
                    .float(motion),
                    .float2(mouth.x, mouth.y),
                    .float(bend),
                    .float(through),
                    .float(light),
                    .float2(centre ?? CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)),
                    .float(box ?? proxy.size.height)),
                maxSampleOffset: CGSize(width: reach, height: reach))
        }
    }
}

/// Plays the bang without a call, for stills and recordings. `-talkBang demo` loops idle,
/// listening and speaking; `-talkBang idle|listening|speaking` holds one. Listening gets
/// syllable-sized loudness steps from a fixed seed. Speaking replays Bang's real first line with
/// the alignment a live call sent for it, on the demo's own clock the way a call runs on the
/// player's, so the mouth moves the way it does on a call.
@Observable
final class TalkBangDemo {
    private(set) var mood: TalkBang.Mood
    private(set) var level: Double = 0
    private var lipSync = LipSync()
    private let clockStart = Date.now
    private let loops: Bool
    private var random = SeededRandom(seed: 7)

    /// "やあ！今日は何を食べた？" as ElevenLabs timed it on 08-12-2026.
    private static let line: (chars: [String], starts: [Double], durations: [Double]) = (
        ["や", "あ", "！", "今", "日", "は", "何", "を", "食", "べ", "た", "？", " "],
        [0, 232, 290, 383, 615, 720, 789, 1091, 1173, 1347, 1451, 1683, 1753],
        [232, 58, 93, 232, 105, 69, 302, 82, 174, 104, 232, 70, 151])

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

    /// Bang's voice now, on the demo's clock.
    func heardNow() -> LipSync.Sample? {
        guard mood == .speaking else { return nil }
        return lipSync.sample(at: Date.now.timeIntervalSince(clockStart))
    }

    /// Runs until the task is cancelled.
    func run() async {
        let script: [(TalkBang.Mood, Double)] = [(.idle, 3), (.listening, 4), (.speaking, 5)]
        var index = 0
        while !Task.isCancelled {
            let (mood, seconds) = loops ? script[index % script.count] : (self.mood, 3600)
            self.mood = mood
            let end = Date.now.addingTimeInterval(seconds)
            switch mood {
            case .idle:
                level = 0
                try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
            case .listening:
                await listen(until: end)
            case .speaking:
                await speak(until: end)
            }
            index += 1
        }
    }

    /// Words of two to four syllables with short gaps between them.
    private func listen(until end: Date) async {
        while Date.now < end, !Task.isCancelled {
            for _ in 0..<random.int(in: 2...4) {
                level = random.double(in: 0.45...0.7)
                try? await Task.sleep(for: .milliseconds(random.int(in: 90...150)))
                level = random.double(in: 0.1...0.3)
                try? await Task.sleep(for: .milliseconds(random.int(in: 40...80)))
            }
            level = 0
            try? await Task.sleep(for: .milliseconds(random.int(in: 160...320)))
        }
    }

    /// The real line, with a loud step on each spoken character and a quiet one on punctuation.
    private func speak(until end: Date) async {
        let line = Self.line
        level = 0
        while Date.now < end, !Task.isCancelled {
            let now = Date.now.timeIntervalSince(clockStart)
            lipSync.add(chars: line.chars, startsMs: line.starts, durationsMs: line.durations, at: now)
            var levels: [Double] = []
            var last = 0.0
            for (char, duration) in zip(line.chars, line.durations) {
                let spoken = char.unicodeScalars.allSatisfy { $0.properties.isAlphabetic }
                let target = spoken ? random.double(in: 0.5...0.95) : 0.1
                for _ in 0..<max(1, Int(duration / 1000 / LipSync.window)) {
                    last += (target - last) * (target > last ? 0.7 : 0.3)
                    levels.append(last)
                }
            }
            lipSync.addLevels(levels, at: now)
            let length = (line.starts.last ?? 0) + (line.durations.last ?? 0)
            try? await Task.sleep(for: .milliseconds(Int(length) + 500))
        }
        lipSync.clear()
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

extension TalkBang {
    /// Compiles the glass shader while the opening plays, so Hello's first frame and Talk's don't
    /// wait on Metal building it.
    static func warmUp() async {
        let zero = Shader.Argument.float(0)
        let shader = ShaderLibrary.talkBang(.float2(1, 1), zero, zero, zero, zero, zero, zero, .float2(0, 0), zero, zero,
                                            zero, .float2(0, 0), zero)
        try? await shader.compile(as: .layerEffect)
    }
}
