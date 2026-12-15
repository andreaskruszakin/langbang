import SwiftUI

/// A repeated word has a different starting point for each occurrence.
struct SubtitleBounds: PreferenceKey {
    static var defaultValue: [Int: Anchor<CGRect>] { [:] }
    static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

/// The line being said, centred, one chip per word on dark glass: reading in romaji, the word and
/// its meaning, with the whole line in English under the chips. The word being said turns into a
/// white chip. The new word's dot flips ink with the chip. Each time it is said `onSaid`
/// gets its frame so a dot can fly from it into your card. A long press shows every row while the
/// subtitles are set to fewer. During a check no English shows at all, not even on a long press,
/// since the meaning is the answer.
struct SubtitleLine: View {
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let clip: Clip
    let time: Double
    /// Follow the speaker until the question arrives. Only then hold on the tested word.
    var testedWord: Int?
    private var focus: Int? { model.round?.asking == true ? testedWord : nil }
    /// The new word started being said, at this frame in `DotFlights.space`.
    var onSaid: ((CGRect) -> Void)?
    @State private var peeking = false

    var body: some View {
        let line = currentLine
        let range = line.from..<max(line.from, min(line.to, clip.tokens.count))
        let dense = range.count > 8
        VStack(spacing: 10) {
            switch mode {
            case .off:
                Label("Ears only. Brave.", systemImage: "ear")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(LBColor.text)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .studyControl(Capsule())
            case .all, .japanese:
                FlowLayout(spacing: dense ? 4 : 6, lineSpacing: dense ? 4 : 6) {
                    ForEach(range, id: \.self) { index in
                        let token = clip.tokens[index]
                        WordColumn(token: token, mark: model.mark(for: token), timing: timing(of: index),
                                   rows: mode == .all, gloss: mode == .all && testedWord == nil ? model.gloss(for: token) : nil,
                                   showGloss: testedWord == nil, dense: dense, onSaid: testedWord == nil ? onSaid : nil,
                                   onTap: model.preview == nil ? { model.openDictionary(tokenIndex: index, in: page) } : nil)
                        .anchorPreference(key: SubtitleBounds.self, value: .bounds) { [index: $0] }
                    }
                }
                .frame(maxWidth: .infinity)
                if mode == .all, testedWord == nil {
                    Text(line.english)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(LBColor.text)
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .transition(.opacity)
                        .accessibilityIdentifier("english-line")
                }
            }
        }
        .shadow(color: .black.opacity(0.55), radius: 10, y: 1)
        .animation(LBMotion.arrive, value: line)
        .onLongPressGesture(minimumDuration: 0.3, perform: {}, onPressingChanged: { pressing in
            withAnimation(LBMotion.press) { peeking = pressing }
        })
    }

    private var mode: SubtitleMode { peeking ? .all : model.subtitleMode }

    /// The line holding the token being said; the first before anyone speaks, the last after.
    /// During a test, the line holding the tested word.
    private var currentLine: ClipLine {
        let lines = clip.sentenceLines
        if let focus, let line = clip.line(of: focus) { return line }
        if let preview = model.preview, preview.pageID == page.id,
           let line = clip.line(of: preview.tokenIndex) { return line }
        return lines.last { line in
            line.from < clip.tokens.count && clip.tokens[line.from].start <= time
        } ?? lines[0]
    }

    private func timing(of index: Int) -> WordColumn.Timing {
        if let focus { return index == focus ? .speaking : .off }
        let token = clip.tokens[index]
        if token.isSpoken(at: time) { return .speaking }
        return time >= token.end ? .spoken : .upcoming
    }
}

/// One word of the subtitle line, as a chip: romaji over the word, its meaning under it.
private struct WordColumn: View {
    enum Timing { case upcoming, speaking, spoken, off }

    let token: Token
    let mark: TokenMark
    let timing: Timing
    /// Reading and meaning rows on, as in "All rows".
    let rows: Bool
    let gloss: String?
    let showGloss: Bool
    let dense: Bool
    var onSaid: ((CGRect) -> Void)?
    let onTap: (() -> Void)?
    @State private var frame: CGRect = .zero

    private var lit: Bool { timing == .speaking }
    private var isNew: Bool { mark == .newWord }

    var body: some View {
        let chip = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let column = VStack(spacing: 0) {
            if rows {
                Text(token.romaji ?? " ")
                    .font(.system(size: 12, weight: .medium))
                    .opacity((token.romaji == nil ? 0 : 0.82) * dim(0.88))
                    .lineLimit(1)
                    .fixedSize()
            }
            Text(token.plain)
                .font(LBFont.japanese(dense ? 20 : 24, weight: .bold))
                .opacity(dim(0.86))
                .fixedSize()
            if rows && showGloss {
                Text(gloss ?? " ")
                    .font(.system(size: 12, weight: .medium))
                    .opacity(0.88 * dim(0.88))
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.top, 1)
            }
        }
        .foregroundStyle(lit ? LBColor.onPrimary : LBColor.text)
        .padding(.horizontal, dense ? 6 : 9)
        .padding(.vertical, 4)
        .frame(minWidth: token.word == nil ? 0 : 44, minHeight: 44)
        .background(lit ? LBColor.primary : LBColor.chip, in: chip)
        .overlay(alignment: .topTrailing) {
            if isNew && timing != .off && showGloss {
                RefractedDot(size: RefractedDot.markerSize, inverted: lit)
                    .padding(RefractedDot.markerPadding)
            }
        }
        // Cross-fading both inks through gray briefly hides the spoken word.
        .animation(nil, value: timing)
        .onGeometryChange(for: CGRect.self) { [track = isNew && onSaid != nil] proxy in
            track ? proxy.frame(in: .named(DotFlights.space)) : .zero
        } action: { frame = $0 }
        .onChange(of: lit) { _, now in
            if now, isNew { onSaid?(frame) }
        }

        if let word = token.word, !showGloss {
            column.accessibilityElement(children: .ignore)
                .accessibilityLabel(token.plain)
                .accessibilityIdentifier("token-\(word)")
        } else if let word = token.word, let onTap {
            Button(action: onTap) { column }
                .buttonStyle(.plain)
                .accessibilityLabel([token.plain, gloss].compactMap { $0 }.joined(separator: ", "))
                .accessibilityHint(isNew ? "New word" : "")
                .accessibilityIdentifier("token-\(word)")
        } else {
            column.accessibilityHidden(true)
        }
    }

    /// Full brightness once said or while being said; `upcoming` for words not said yet.
    private func dim(_ upcoming: Double) -> Double {
        switch timing {
        case .speaking, .spoken: 1
        case .upcoming: upcoming
        case .off: 0.85
        }
    }
}

/// A word's level as four short bars, one filled per level. `hot` paints the newest one red, for
/// the moment it fills in.
struct Pips: View {
    let level: Int
    var hot = false
    var width: CGFloat = 12
    var height: CGFloat = 4

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<StudyRules.topLevel, id: \.self) { index in
                Capsule()
                    .fill(color(index))
                    .frame(width: width, height: height)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Level \(level) of \(StudyRules.topLevel)")
    }

    private func color(_ index: Int) -> Color {
        if index < level {
            if hot && index == level - 1 { return LBColor.accent }
            return LBColor.text
        }
        return LBColor.text.opacity(0.28)
    }
}
