import SwiftUI

/// Hello: seven rows of real words from the dictionary drift across the top, alternate rows in
/// opposite directions, every seventh pill red, and Bang stands over them as glass. The pills bend
/// as they pass through him: `TalkBang.metal` on its light-ground path, the one screen where there
/// is something behind the glass. The wordmark, the headline (word by word) and the line under it
/// rise in at the bottom. Under Reduce Motion the pills and Bang stand still; the bend stays.
struct HelloStep: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                TimelineView(.animation(paused: reduceMotion)) { context in
                    let seconds = reduceMotion ? 0 : context.date.timeIntervalSince(start)
                    ZStack {
                        LBColor.paper
                        WordPills(words: pillWords, seconds: seconds)
                    }
                    .modifier(BangGlass(time: seconds.truncatingRemainder(dividingBy: 3600), level: poked ? 0.9 : 0,
                                        listen: 0, speak: poked ? 1 : 0, heat: 1, motion: reduceMotion ? 0 : 1,
                                        mouth: [1, 1], bend: 22, through: 0.42, light: 1, centre: centre,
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
                    BangMark(height: 26)
                    Text(OnboardingCopy.Hello.wordmark).font(.system(size: 17, weight: .bold))
                }
                .padding(.bottom, 14)
                .onboardingRise(0)
                OnboardingHeadline(title: OnboardingCopy.Hello.title, size: LBOnboard.hero, firstWord: 3)
                    .fixedSize(horizontal: false, vertical: true)
                Text(OnboardingCopy.Hello.subtitle)
                    .font(.system(size: 17))
                    .foregroundStyle(LBColor.paperMuted)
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

    /// Short, common words that read at a glance, with their first meaning. The same every launch.
    private var pillWords: [(written: String, meaning: String)] {
        app.library.words.values
            .filter { !$0.isGrammar && !$0.isName && $0.written.count <= 4 && $0.shortMeaning.count <= 14 }
            .sorted { ($0.band.rawValue, $0.id) < ($1.band.rawValue, $1.id) }
            .prefix(16)
            .map { (written: $0.written, meaning: $0.shortMeaning) }
    }
}

/// The drifting rows. One clock drives every row's offset, so the drift is a transform each frame
/// and nothing is laid out again.
private struct WordPills: View {
    let words: [(written: String, meaning: String)]
    let seconds: TimeInterval
    private let rows = 7
    private let perRow = 8

    var body: some View {
        // The rows are wider than the screen; they sit in an overlay so they never widen the layout.
        Color.clear
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 10) {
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
            let word = words[(row * 3 + index) % words.count]
            return Pill(written: word.written, meaning: word.meaning, red: (row * perRow + index) % 7 == 3)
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
    let red: Bool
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
            copy
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 + 10 }
            copy
        }
        .fixedSize()
        .offset(x: -start - drift)
    }

    private var drift: CGFloat {
        guard width > 0 else { return 0 }
        let travelled = (CGFloat(seconds) * speed).truncatingRemainder(dividingBy: width)
        return reversed ? width - travelled : travelled
    }

    private var copy: some View {
        HStack(spacing: 10) {
            ForEach(Array(pills.enumerated()), id: \.offset) { _, pill in
                HStack(spacing: 8) {
                    Text(pill.written)
                        .font(LBFont.japanese(19, weight: .bold))
                        .foregroundStyle(pill.red ? LBColor.onAccent : LBColor.paperInk)
                    Text(pill.meaning)
                        .font(.system(size: 14))
                        .foregroundStyle(pill.red ? LBColor.onAccent.opacity(0.85) : LBColor.paperMuted)
                }
                .padding(.horizontal, 16)
                .frame(height: LBOnboard.pill)
                .background(pill.red ? LBColor.accent : LBColor.paperCard, in: Capsule())
            }
        }
    }
}
