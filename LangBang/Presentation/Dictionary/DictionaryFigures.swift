import SwiftUI

/// A word's pitch as the dictionary draws it: the morae in kana, a dot over each one, high or low,
/// joined by a line, and a hollow dot after the word for a particle that follows. Beside it, where
/// the pitch falls, in words.
struct PitchLine: View {
    @Environment(\.dictionaryColors) private var colors
    let pitch: PitchAccent

    private let rise: CGFloat = 10
    private let dot: CGFloat = 5

    var body: some View {
        let highs = pitch.highs
        // Every column one width, so the dots sit over their morae; ちょ takes two kana.
        let column = max(18, CGFloat(pitch.morae.map(\.count).max() ?? 1) * 15)
        HStack(alignment: .bottom, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Canvas { context, _ in
                    let points = highs.enumerated().map { index, high in
                        CGPoint(x: column * (CGFloat(index) + 0.5), y: high ? dot / 2 : dot / 2 + rise)
                    }
                    context.stroke(Path { $0.addLines(points) }, with: .color(colors.text), lineWidth: 1.5)
                    for (index, point) in points.enumerated() {
                        let circle = Path(ellipseIn: CGRect(x: point.x - dot / 2, y: point.y - dot / 2, width: dot, height: dot))
                        if index == points.count - 1 {
                            context.fill(circle, with: .color(colors.background))
                            context.stroke(circle, with: .color(colors.text), lineWidth: 1.5)
                        } else {
                            context.fill(circle, with: .color(colors.text))
                        }
                    }
                }
                .frame(width: column * CGFloat(highs.count), height: rise + dot)
                HStack(spacing: 0) {
                    ForEach(Array(pitch.morae.enumerated()), id: \.offset) { _, mora in
                        Text(mora)
                            .font(LBFont.japanese(14, weight: .medium))
                            .frame(width: column)
                    }
                }
            }
            Text(summary)
                .font(.system(size: 14))
                .foregroundStyle(colors.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pitch: \(summary)")
        .accessibilityIdentifier("pitch")
    }

    /// Where the pitch falls, as a person would say it.
    private var summary: String {
        switch pitch.drop {
        case 0: "Rises, then stays up"
        case 1: "Starts high, then falls"
        case pitch.morae.count: "Falls on the word after it"
        default: "Falls after \(pitch.morae[pitch.drop - 1])"
        }
    }
}

/// A kanji's strokes in the order they are written: one small square per stroke, the strokes before
/// it in gray, this one in ink, and a red dot where the pen starts. The row scrolls sideways for a
/// kanji with many strokes.
struct StrokeOrder: View {
    @Environment(\.dictionaryColors) private var colors
    let paths: [String]

    private let side: CGFloat = 48

    var body: some View {
        let strokes = paths.map { StrokePath.parse($0) }
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(strokes.indices, id: \.self) { index in
                    Canvas { context, size in
                        let scale = size.width / 109
                        let transform = CGAffineTransform(scaleX: scale, y: scale)
                        let style = StrokeStyle(lineWidth: 4.5 * scale, lineCap: .round, lineJoin: .round)
                        for earlier in strokes[..<index] {
                            context.stroke(Path(segments: earlier).applying(transform), with: .color(colors.text.opacity(0.22)), style: style)
                        }
                        context.stroke(Path(segments: strokes[index]).applying(transform), with: .color(colors.text), style: style)
                        if case .move(let start) = strokes[index].first {
                            let point = start.applying(transform)
                            context.fill(Path(ellipseIn: CGRect(x: point.x - 2.5, y: point.y - 2.5, width: 5, height: 5)),
                                         with: .color(colors.accent))
                        }
                    }
                    .frame(width: side, height: side)
                    .background(colors.row, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

extension Path {
    /// A stroke from `StrokePath`, in KanjiVG's 109 by 109 box.
    init(segments: [StrokeSegment]) {
        self.init()
        for segment in segments {
            switch segment {
            case .move(let point): move(to: point)
            case .line(let point): addLine(to: point)
            case .curve(let end, let control1, let control2): addCurve(to: end, control1: control1, control2: control2)
            case .close: closeSubpath()
            }
        }
    }
}
