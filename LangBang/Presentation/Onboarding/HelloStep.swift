import SwiftUI

/// Hello: up to seven rows of words drift across the top, alternate rows in opposite directions, every
/// seventh pill bright, and Bang stands over them as glass. The words come from ten languages.
/// The pills dim behind Bang and bend through the same glass as Talk.
/// The wordmark, the headline (word by word) and the line under it
/// rise in at the bottom. Under Reduce Motion the pills and Bang stand still; the bend stays.
struct HelloStep: View {
    @Environment(\.cardsStill) private var reduceMotion
    let flow: OnboardingFlow
    /// Bang talking for a moment after a tap.
    @State private var poked = false
    @State private var start = Date.now

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { proxy in
                let size = proxy.size
                let scale = min(1, size.height / LBOnboard.Place.pillsHeight)
                let centre = CGPoint(x: size.width / 2, y: size.height / 2)
                // 60 a second: the pills drift 14 points a second, so 120 on a ProMotion screen
                // doubles the glass shader's work for nothing anyone can see.
                TimelineView(.animation(minimumInterval: 1.0 / 60, paused: reduceMotion)) { context in
                    let seconds = reduceMotion ? 0 : context.date.timeIntervalSince(start)
                    ZStack {
                        LBColor.ink
                        WordPills(words: Self.pillWords, seconds: seconds, height: size.height)
                        RadialGradient(stops: [.init(color: LBColor.ink.opacity(0.8), location: 0),
                                               .init(color: LBColor.ink.opacity(0.62), location: 0.45),
                                               .init(color: LBColor.ink.opacity(0), location: 1)],
                                       center: .center, startRadius: 0,
                                       endRadius: LBOnboard.Place.helloGlow * scale)
                            .frame(width: LBOnboard.Place.helloGlow * 2 * scale,
                                   height: LBOnboard.Place.helloGlow * 2 * scale)
                            .position(centre)
                            .allowsHitTesting(false)
                    }
                    .modifier(BangGlass(time: seconds.truncatingRemainder(dividingBy: 3600), level: poked ? 0.9 : 0,
                                        listen: 0, speak: poked ? 1 : 0, heat: 0.45, motion: reduceMotion ? 0 : 1,
                                        mouth: [1, 1], bend: 10, through: 0.28, centre: centre,
                                        box: LBOnboard.Place.helloBangSize * 840 / 684 * scale))
                }
                .overlay {
                    Button { poke(at: CGPoint(x: centre.x, y: centre.y + LBOnboard.Place.pillsTop)) } label: {
                        Color.clear
                    }
                    .buttonStyle(.plain)
                    .frame(width: LBOnboard.Place.helloBangSize * 0.6 * scale, height: LBOnboard.Place.helloBangSize * scale)
                    .position(centre)
                    .accessibilityLabel(OnboardingCopy.bang)
                    .accessibilityIdentifier("bang")
                }
            }
            .frame(maxHeight: LBOnboard.Place.pillsHeight)
            .padding(.top, LBOnboard.Place.pillsTop)
            Spacer(minLength: 16)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    BangMark(height: 26, color: .white).bangLight(height: 26)
                    Text(OnboardingCopy.Hello.wordmark).font(.system(size: 17, weight: .bold))
                }
                .padding(.bottom, 14)
                .onboardingRise(0)
                OnboardingHeadline(title: OnboardingCopy.Hello.title, size: LBOnboard.hero, firstWord: 3)
                    .fixedSize(horizontal: false, vertical: true)
                Text(OnboardingCopy.Hello.subtitle)
                    .font(.system(size: 17))
                    .foregroundStyle(LBColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
                    .onboardingRise(5)
            }
            .padding(.horizontal, LBOnboard.headingInset)
            .padding(.bottom, 30)
        }
    }

    /// A tap on Bang: a tick, a few small bangs, and his two bangs part for a moment.
    private func poke(at point: CGPoint) {
        OnboardHaptic.tick.play()
        flow.burst(at: point, pieces: 8)
        withAnimation(.spring(response: 0.2, dampingFraction: 0.35)) { poked = true }
        Task {
            try? await Task.sleep(for: .milliseconds(260))
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { poked = false }
        }
    }

    /// Short words from the ten languages in the catalogue, with what they mean, neighbours from
    /// different languages. Flirty on purpose, like the headline. A constant: this view redraws
    /// every frame, so nothing here may be worked out per frame.
    private static let pillWords: [(written: String, meaning: String)] = [
        ("大好き", "love it"), ("hola", "hi"), ("사랑해", "love you"), ("merci", "thanks"), ("lecker", "tasty"),
        ("你好", "hello"), ("ciao", "hi"), ("beijo", "kiss"), ("gezellig", "cosy"), ("aşkım", "my love"),
        ("大丈夫", "fine"), ("guapo", "cute"), ("진짜", "really"), ("bisou", "kiss"), ("Schatz", "darling"),
        ("加油", "go for it"), ("bello", "pretty"), ("saudade", "longing"), ("lekker", "nice"), ("tamam", "okay"),
        ("ちょっと", "a bit"), ("vale", "okay"), ("맛있어", "tasty"), ("génial", "great"), ("genau", "exactly"),
        ("好吃", "tasty"), ("dai", "come on"), ("obrigado", "thanks"), ("doei", "bye"), ("merhaba", "hello"),
        ("美味しい", "tasty"), ("fiesta", "party"), ("안녕", "hi"), ("oui", "yes"), ("tschüss", "bye"),
    ]
}

/// The drifting rows. One clock drives every row's offset, so the drift is a transform each frame
/// and nothing is laid out again.
private struct WordPills: View {
    let words: [(written: String, meaning: String)]
    let seconds: TimeInterval
    let height: CGFloat
    // Reserve space above the wordmark, then fit whole pills in the remaining height.
    private var rows: Int { min(7, max(0, Int((height - 6) / (LBOnboard.pill + 6)))) }
    private var gap: CGFloat {
        min(10, (height - 12 - CGFloat(rows) * LBOnboard.pill) / CGFloat(max(1, rows - 1)))
    }
    private let perRow = 8

    var body: some View {
        // The rows are wider than the screen; they sit in an overlay so they never widen the layout.
        Color.clear
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: gap) {
                    ForEach(0..<rows, id: \.self) { row in
                        PillRow(pills: pills(row), seconds: seconds, speed: speed(row), reversed: row % 2 == 1,
                                start: CGFloat(40 + row * 34))
                    }
                }
            }
            .clipped()
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.14),
                                       .init(color: .black, location: 0.86), .init(color: .clear, location: 1)],
                               startPoint: .leading, endPoint: .trailing)
            }
            .accessibilityHidden(true)
    }

    private func pills(_ row: Int) -> [Pill] {
        guard !words.isEmpty else { return [] }
        return (0..<perRow).map { index in
            let word = words[(row * perRow + index) % words.count]
            return Pill(written: word.written, meaning: word.meaning, bright: (row * perRow + index) % 7 == 3)
        }
    }

    /// Rows move at slightly different speeds so the field never lines up into a grid.
    private func speed(_ row: Int) -> CGFloat {
        LBOnboard.pillDrift * [1, 0.83, 0.73, 0.9, 1.1, 0.8, 0.95][row % 7]
    }
}

private struct Pill: Hashable {
    let written: String
    let meaning: String
    let bright: Bool
}

/// One row, drawn twice end to end so it loops: the offset wraps at one copy's width.
private struct PillRow: View {
    let pills: [Pill]
    let seconds: TimeInterval
    let speed: CGFloat
    let reversed: Bool
    /// How far the row starts pulled to the left, so the rows don't begin in a column.
    let start: CGFloat
    @State private var width: CGFloat = 0

    var body: some View {
        HStack(spacing: 10) {
            PillStrip(pills: pills).equatable()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 + 10 }
            PillStrip(pills: pills).equatable()
        }
        .fixedSize()
        .offset(x: -start - drift)
    }

    private var drift: CGFloat {
        guard width > 0 else { return 0 }
        let travelled = (CGFloat(seconds) * speed).truncatingRemainder(dividingBy: width)
        return reversed ? width - travelled : travelled
    }
}

/// One copy of a row's pills. Equatable and built from the words alone, so the clock that moves the
/// row every frame skips it: only the row's offset changes, and the pills are laid out once.
private struct PillStrip: View, Equatable {
    let pills: [Pill]

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Array(pills.enumerated()), id: \.offset) { _, pill in
                HStack(spacing: 8) {
                    Text(pill.written)
                        .font(LBFont.japanese(19, weight: .bold))
                        .foregroundStyle(pill.bright ? LBColor.onPrimary : LBColor.text)
                    Text(pill.meaning)
                        .font(.system(size: 14))
                        .foregroundStyle(pill.bright ? LBColor.onPrimary.opacity(0.72) : LBColor.textMuted)
                }
                .padding(.horizontal, 16)
                .frame(height: LBOnboard.pill)
                .background(pill.bright ? LBColor.primary : LBColor.card, in: Capsule())
            }
        }
    }
}
