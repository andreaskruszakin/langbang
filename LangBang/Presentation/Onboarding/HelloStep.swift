import SwiftUI

/// Hello: seven rows of real words from the dictionary drift behind the headline, alternate rows in
/// opposite directions, every seventh pill red. Under Reduce Motion they stand still. TunnelVision's
/// scrolling habit pills, with words in place of habits.
struct HelloStep: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WordPills(words: pillWords)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    BangMark(size: 24)
                    Text("LangBang").font(.system(size: 17, weight: .bold))
                }
                .padding(.bottom, 14)
                .onboardingRise(0)
                HeroTitle(text: OnboardingCopy.Hello.title)
                    .onboardingRise(1)
                Text(OnboardingCopy.Hello.subtitle)
                    .font(.system(size: 17))
                    .foregroundStyle(LBColor.paperMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
                    .onboardingRise(2)
            }
            .padding(.horizontal, LBOnboard.headingInset)
            .padding(.bottom, LBOnboard.headingToBody)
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

/// Hello's headline, ten points over the steps' headlines.
private struct HeroTitle: View {
    let text: String
    @ScaledMetric(relativeTo: .largeTitle) private var size = LBOnboard.hero

    var body: some View {
        Text(text)
            .font(LBFont.headline(size))
            .tracking(-0.03 * size)
            .foregroundStyle(LBColor.paperInk)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The drifting rows. One clock drives every row's offset, so the drift is a transform each frame
/// and nothing is laid out again.
private struct WordPills: View {
    let words: [(written: String, meaning: String)]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let rows = 7
    private let perRow = 8

    var body: some View {
        // The rows are wider than the screen; they sit in an overlay so they never widen the layout.
        Color.clear
            .overlay(alignment: .topLeading) {
                TimelineView(.animation(paused: reduceMotion)) { context in
                    let seconds = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(0..<rows, id: \.self) { row in
                            PillRow(pills: pills(row), seconds: seconds, speed: speed(row), reversed: row % 2 == 1,
                                    start: CGFloat(40 + row * 34))
                        }
                    }
                }
            }
            .clipped()
        .mask {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.14),
                                   .init(color: .black, location: 0.86), .init(color: .clear, location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        }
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
