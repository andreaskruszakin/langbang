import SwiftUI

/// The line being said, centred, one chip per word on dark glass: reading in romaji, the word and
/// its meaning, with the whole line in English under the chips. The word being said turns into a
/// white chip and grows 6%; upcoming words stay dim, so brightness only ever shows time. The round's
/// new word sits on the feed's glass, red and blue at its edges, and each time it is said `onSaid`
/// gets its frame so a dot can fly from it into your card. A long press shows every row while the
/// subtitles are set to fewer. During a check no English shows at all, not even on a long press,
/// since the meaning is the answer.
struct SubtitleLine: View {
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let clip: Clip
    let time: Double
    /// During a test: the tested word is lit and the rest dimmed, whatever the time.
    var focus: Int?
    /// The new word started being said, at this frame in `DotFlights.space`.
    var onSaid: ((CGRect) -> Void)?
    @State private var peeking = false

    var body: some View {
        let line = currentLine
        let range = line.from..<max(line.from, min(line.to, clip.tokens.count))
        VStack(spacing: 10) {
            switch mode {
            case .off:
                Label("Ears only. Brave.", systemImage: "ear")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(LBColor.text)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .spillGlass(Capsule())
            case .all, .japanese:
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(range, id: \.self) { index in
                        let token = clip.tokens[index]
                        WordColumn(token: token, mark: model.mark(for: token), timing: timing(of: index),
                                   rows: mode == .all, gloss: mode == .all && focus == nil ? model.gloss(for: token) : nil,
                                   onSaid: focus == nil ? onSaid : nil) {
                            model.openDictionary(tokenIndex: index, in: page)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                if mode == .all, focus == nil {
                    Text(line.english)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(LBColor.text)
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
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
        return lines.last { line in
            line.from < clip.tokens.count && clip.tokens[line.from].start <= time
        } ?? lines[0]
    }

    private func timing(of index: Int) -> WordColumn.Timing {
        if let focus { return index == focus ? .speaking : .off }
        let token = clip.tokens[index]
        if time >= token.start && time < token.end { return .speaking }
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
    var onSaid: ((CGRect) -> Void)?
    let onTap: () -> Void
    @State private var frame: CGRect = .zero

    private var lit: Bool { timing == .speaking }
    private var isNew: Bool { mark == .newWord }

    var body: some View {
        let chip = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let column = VStack(spacing: 0) {
            if rows {
                Text(token.romaji ?? " ")
                    .font(.system(size: 11, weight: .medium))
                    .opacity((token.romaji == nil ? 0 : 0.82) * dim(0.5))
                    .lineLimit(1)
                    .fixedSize()
            }
            Text(token.plain)
                .font(LBFont.japanese(24, weight: .bold))
                .opacity(dim(0.58))
                .fixedSize()
            if rows {
                Text(gloss ?? " ")
                    .font(.system(size: 11, weight: .medium))
                    .opacity((gloss == nil ? 0 : 0.88) * dim(0.5))
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.top, 1)
            }
        }
        .foregroundStyle(lit && !isNew ? Color.black : LBColor.text)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background {
            if isNew {
                Color.clear.spillGlass(chip, on: lit)
            } else {
                chip.fill(lit ? Color.white : LBColor.chip)
            }
        }
        .spillSplit(isNew ? 0.75 : 0)
        .opacity(timing == .off ? 0.5 : 1)
        .scaleEffect(lit ? 1.06 : 1)
        .animation(.easeOut(duration: 0.12), value: timing)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(DotFlights.space)) } action: { frame = $0 }
        .onChange(of: lit) { _, now in
            if now, isNew { onSaid?(frame) }
        }

        if let word = token.word {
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
        case .off: 0.6
        }
    }
}

/// A word's level as four short bars, one filled per level. `hot` paints the newest one red, for
/// the moment it fills in.
struct Pips: View {
    let level: Int
    var hot = false
    var onPaper = true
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
            return onPaper ? LBColor.paperInk : LBColor.text
        }
        return onPaper ? LBColor.paperPip : Color.white.opacity(0.28)
    }
}
