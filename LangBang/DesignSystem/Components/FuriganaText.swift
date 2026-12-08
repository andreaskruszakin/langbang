import SwiftUI

/// Japanese text with furigana over each kanji run, built from `{漢字|かんじ}` markup.
/// Kana-only text keeps an empty ruby line so a row of words shares one baseline.
struct FuriganaText: View {
    let segments: [RubySegment]
    var size: CGFloat
    var weight: Font.Weight = .bold
    var color: Color
    var rubyColor: Color? = nil
    var showRuby = true

    init(_ markup: String, size: CGFloat, weight: Font.Weight = .bold, color: Color,
         rubyColor: Color? = nil, showRuby: Bool = true) {
        self.segments = RubySegment.parse(markup)
        self.size = size
        self.weight = weight
        self.color = color
        self.rubyColor = rubyColor
        self.showRuby = showRuby
    }

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 0) {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                VStack(spacing: 0) {
                    if showRuby {
                        Text(segment.ruby ?? " ")
                            .font(LBFont.japanese(size * 0.42, weight: .semibold))
                            .foregroundStyle(rubyColor ?? color.opacity(0.85))
                            .opacity(segment.ruby == nil ? 0 : 1)
                            .fixedSize()
                            .lineLimit(1)
                    }
                    Text(segment.base)
                        .font(LBFont.japanese(size, weight: weight))
                        .foregroundStyle(color)
                        .fixedSize()
                }
            }
        }
    }
}
