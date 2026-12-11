import SwiftUI

/// The line being said, centred, one column per word: reading in romaji, the word, its level mark
/// and its meaning, with the whole line in English under the columns. Words light as they are said
/// and upcoming words stay dim, so brightness only ever shows time. The mark under a word is the
/// only colour: a red bar for the round's new word, four pips for a word being learned, nothing for
/// a known word. A long press shows every row while the subtitles are set to fewer. During a check
/// no English shows at all, not even on a long press, since the meaning is the answer.
struct SubtitleLine: View {
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let clip: Clip
    let time: Double
    /// During a test: the tested word is lit and the rest dimmed, whatever the time.
    var focus: Int?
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
                    .background(LBColor.pill, in: Capsule())
            case .all, .japanese:
                FlowLayout(spacing: 5, lineSpacing: 8) {
                    ForEach(range, id: \.self) { index in
                        let token = clip.tokens[index]
                        WordColumn(token: token, mark: model.mark(for: token), timing: timing(of: index),
                                   rows: mode == .all, gloss: mode == .all && focus == nil ? model.gloss(for: token) : nil) {
                            model.openDictionary(tokenIndex: index, in: page)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                if mode == .all, focus == nil {
                    Text(line.english)
                        .font(.system(size: 16, weight: .semibold))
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

/// One word of the subtitle line, as a column of four rows.
private struct WordColumn: View {
    enum Timing { case upcoming, speaking, spoken, off }

    let token: Token
    let mark: TokenMark
    let timing: Timing
    /// Reading and meaning rows on, as in "All rows".
    let rows: Bool
    let gloss: String?
    let onTap: () -> Void

    var body: some View {
        let column = VStack(spacing: 0) {
            if rows {
                Text(token.romaji ?? " ")
                    .font(.system(size: 12, weight: .medium))
                    .opacity((token.romaji == nil ? 0 : 0.82) * dim(0.5))
                    .lineLimit(1)
                    .fixedSize()
            }
            Text(token.plain)
                .font(LBFont.japanese(30, weight: .bold))
                .opacity(dim(0.58))
                .fixedSize()
                .scaleEffect(timing == .speaking && rows ? 1.07 : 1, anchor: .bottom)
            WordMark(mark: mark)
                .padding(.top, 3)
                .opacity(timing == .off ? 0.32 : 1)
            if rows {
                Text(gloss ?? " ")
                    .font(.system(size: 12, weight: .medium))
                    .opacity((gloss == nil ? 0 : 0.88) * dim(0.5))
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.top, 4)
            }
        }
        .foregroundStyle(LBColor.text)
        .animation(LBMotion.press, value: timing)

        if let word = token.word {
            Button(action: onTap) { column }
                .buttonStyle(.plain)
                .accessibilityLabel([token.plain, gloss].compactMap { $0 }.joined(separator: ", "))
                .accessibilityHint(mark == .newWord ? "New word" : "")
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
        case .off: 0.32
        }
    }
}

/// The mark under a word: the red bar for the round's new word, four pips for a word being
/// learned with one filled per level, and an empty row for a known word so the columns line up.
struct WordMark: View {
    let mark: TokenMark
    var onPaper = false

    var body: some View {
        switch mark {
        case .newWord:
            Capsule().fill(LBColor.accent).frame(height: 4)
                .accessibilityLabel("New word")
        case .learning(let level):
            Pips(level: level, onPaper: onPaper, width: 7, height: 3)
                .frame(height: 4)
        case .none:
            Color.clear.frame(width: 1, height: 4)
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
