import SwiftUI

/// Words and the round summary present a sheet. A subtitle already has its own paper card.
struct DictionarySheet: View {
    let selection: DictionarySelection

    var body: some View {
        DictionaryEntry(selection: selection)
            .padding(.top, 14)
            .presentationDetents([.fraction(0.7), .large])
            .presentationCornerRadius(30)
            .presentationBackground(LBColor.sheet)
            .presentationDragIndicator(.visible)
    }
}

struct DictionaryColors {
    var text = LBColor.text
    var muted = LBColor.textMuted
    var row = LBColor.sheetRow
    var background = LBColor.ink
    var accent = LBColor.accentText

    static let paper = DictionaryColors(text: LBColor.paperInk, muted: LBColor.cardMuted,
                                        row: LBColor.paperInk.opacity(0.07), background: LBColor.paperCard,
                                        accent: LBColor.accent)
}

extension EnvironmentValues {
    @Entry var dictionaryColors = DictionaryColors()
}

struct DictionaryEntry: View {
    @Environment(\.dictionaryColors) private var colors
    @Environment(AppModel.self) private var app
    let clip: Clip
    @State private var tokenIndex: Int
    @State private var tab: Tab = .meaning
    @State private var hears = 0

    enum Tab: String, CaseIterable, Identifiable {
        case meaning = "Meaning", japanese = "日本語", kanji = "Kanji", grammar = "Grammar"
        var id: String { rawValue }
    }

    init(selection: DictionarySelection) {
        clip = selection.clip
        _tokenIndex = State(initialValue: selection.tokenIndex)
    }

    private var token: Token { clip.tokens[tokenIndex] }
    private var word: Word? { token.word.flatMap { app.library.words[$0] } }

    var body: some View {
        VStack(spacing: 0) {
            LineStrip(clip: clip, selected: tokenIndex) { index in
                withAnimation(LBMotion.arrive) { tokenIndex = index }
            }
            TabTrack(selection: $tab)
                .padding(.horizontal, 16)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch tab {
                    case .meaning: meaning
                    case .japanese: japanese
                    case .kanji: kanji
                    case .grammar: grammar
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .foregroundStyle(colors.text)
        .font(.system(size: 15))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dictionary")
        .onAppear {
            if let name = app.options.dictionaryTab, let launch = Tab.allCases.first(where: { "\($0)" == name }) {
                tab = launch
            }
        }
    }

    // MARK: Tabs

    private var headword: some View {
        HStack(spacing: 14) {
            Text(word?.written ?? token.plain)
                .font(LBFont.japanese(40, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityIdentifier("dictionary-word")
            Spacer(minLength: 8)
            Button {
                hears += 1
                WordVoice.shared.say(word?.reading ?? token.reading, meaning: word?.shortMeaning ?? token.gloss)
            } label: {
                LBIcon.hear.image(22)
                    .iconPress(.hear, trigger: hears)
                    .frame(width: 46, height: 46)
                    .background(colors.row, in: Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Hear it")
            .accessibilityIdentifier("dictionary-hear")
        }
    }

    /// The reading in kana and in romaji, under the headword.
    @ViewBuilder private func readings(_ word: Word) -> some View {
        HStack(spacing: 10) {
            if word.reading != word.written {
                Text(word.reading)
                    .font(LBFont.japanese(17, weight: .regular))
                    .foregroundStyle(colors.text)
            }
            Text(word.romaji)
        }
        .font(.system(size: 14))
        .foregroundStyle(colors.muted)
        .padding(.top, 6)
    }

    /// The facts Meaning and 日本語 share: the kind of word, how common it is, where its pitch falls,
    /// and how the clip changed it.
    private func facts(_ word: Word) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 9) {
            GridRow {
                Text("Kind of word").foregroundStyle(colors.muted)
                Text(word.isName ? "name" : word.pos).fontWeight(.medium)
            }
            GridRow {
                Text("How common").foregroundStyle(colors.muted)
                HStack(spacing: 8) {
                    Text(word.band.short).fontWeight(.medium)
                    CommonBars(filled: word.band.bars)
                }
            }
            if let pitch = word.pitch {
                GridRow(alignment: .center) {
                    Text("Pitch").foregroundStyle(colors.muted)
                    PitchLine(pitch: pitch)
                }
            }
            if let form = token.form {
                GridRow {
                    Text("In this bang").foregroundStyle(colors.muted)
                    Text("\(form.label), \(form.rule)").fontWeight(.medium)
                }
            }
        }
        .padding(.top, 16)
    }

    @ViewBuilder private var meaning: some View {
        headword
        if let word {
            readings(word)
            facts(word)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(word.meanings.enumerated()), id: \.offset) { index, sense in
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text("\(index + 1)")
                            .foregroundStyle(colors.muted)
                            .frame(width: 20, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(sense)
                            if index == usedSense(in: word) {
                                Text("How it is used in this bang")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(colors.accent)
                            }
                        }
                    }
                    .font(.system(size: 16))
                    .lineSpacing(2)
                }
            }
            .padding(.top, 16)

            KnowButton(wordID: word.id, clipID: clip.id)
                .padding(.top, 18)
        } else {
            Text("No entry for this word yet.")
                .foregroundStyle(colors.muted)
                .padding(.top, 12)
        }
    }

    /// The sense the clip's gloss names, when one of them does.
    private func usedSense(in word: Word) -> Int? {
        guard let gloss = token.gloss?.lowercased(), !gloss.isEmpty else { return nil }
        return word.meanings.firstIndex { $0.lowercased().contains(gloss) }
    }

    /// The same entry as Meaning, with the definition written in Japanese.
    @ViewBuilder private var japanese: some View {
        headword
        if let word {
            readings(word)
            facts(word)
        }
        if let definition = word?.definitionJa {
            Text(definition)
                .font(LBFont.japanese(17, weight: .regular))
                .lineSpacing(5)
                .padding(.top, 16)
                .accessibilityIdentifier("definition-ja")
        } else {
            Text("No Japanese definition for this word yet.")
                .foregroundStyle(colors.muted)
                .padding(.top, 16)
        }
        if let example = word?.example {
            VStack(alignment: .leading, spacing: 4) {
                Text(example.jp).font(LBFont.japanese(16, weight: .medium))
                Text(example.en).foregroundStyle(colors.muted)
            }
            .padding(.top, 18)
        }
    }

    @ViewBuilder private var kanji: some View {
        if let entries = word?.kanji, !entries.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                    if index > 0 {
                        Rectangle().fill(colors.text.opacity(0.08)).frame(height: 1).padding(.vertical, 22)
                    }
                    KanjiDetail(entry: entry)
                }
            }
        } else {
            headword
            Text("No kanji in this word. It is written in kana.")
                .foregroundStyle(colors.muted)
                .padding(.top, 12)
        }
    }

    /// The line as its parts, the one holding the selected word tinted; a short summary of how the
    /// line is built; and the selected part's note. A tap on a part selects its first word, so the
    /// line along the top follows.
    @ViewBuilder private var grammar: some View {
        let line = clip.line(of: tokenIndex) ?? clip.sentenceLines[0]
        if let grammar = line.grammar {
            let selected = grammar.part(holding: tokenIndex)
            FlowLayout(spacing: 6, lineSpacing: 6, leading: true) {
                ForEach(Array(grammar.parts.enumerated()), id: \.offset) { index, part in
                    Button {
                        let first = (part.from..<part.to).first { clip.tokens[$0].word != nil } ?? part.from
                        withAnimation(LBMotion.press) { tokenIndex = first }
                    } label: {
                        Text(text(of: part))
                            .font(LBFont.japanese(19, weight: .bold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(index == selected ? LBColor.accent.opacity(0.16) : colors.row,
                                        in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("\(text(of: part)), \(part.label)")
                    .accessibilityAddTraits(index == selected ? .isSelected : [])
                    .accessibilityIdentifier("grammar-part-\(index)")
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(line.english).font(.system(size: 16, weight: .medium))
                Text(grammar.summary)
                    .foregroundStyle(colors.muted)
                    .accessibilityIdentifier("grammar-summary")
            }
            .font(.system(size: 15))
            .lineSpacing(2)
            .padding(.top, 18)
            if let selected {
                let part = grammar.parts[selected]
                VStack(alignment: .leading, spacing: 6) {
                    Text(part.label).font(.system(size: 15, weight: .semibold))
                    Text(part.note)
                        .font(.system(size: 16))
                        .lineSpacing(2)
                        .accessibilityIdentifier("grammar-note")
                }
                .padding(.top, 14)
                .overlay(alignment: .top) { Rectangle().fill(colors.text.opacity(0.08)).frame(height: 1) }
                .padding(.top, 18)
                .id(selected)
                .transition(.opacity)
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Text("The whole line").font(.system(size: 13, weight: .semibold)).foregroundStyle(colors.muted)
                Text(line.english).font(.system(size: 16))
            }
            Text(word?.grammar ?? "Nothing to note on how this word is used yet.")
                .font(.system(size: 16))
                .foregroundStyle(word?.grammar == nil ? colors.muted : colors.text)
                .lineSpacing(2)
                .padding(.top, 16)
        }
    }

    private func text(of part: GrammarPart) -> String {
        clip.tokens[part.from..<min(part.to, clip.tokens.count)].map(\.plain).joined()
    }
}

/// One kanji on the Kanji tab: the character with its meaning and readings, its strokes in order,
/// its radical, how common it is, the kanji it is part of, and words written with it.
private struct KanjiDetail: View {
    @Environment(\.dictionaryColors) private var colors
    let entry: KanjiEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 14) {
                Text(entry.char)
                    .font(LBFont.japanese(46, weight: .semibold))
                    .frame(width: 72, height: 72)
                    .background(colors.row, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 5) {
                    GridRow {
                        Text("Means").foregroundStyle(colors.muted)
                        Text(entry.meaning).fontWeight(.medium)
                    }
                    if !entry.on.isEmpty {
                        GridRow {
                            Text("Chinese reading").foregroundStyle(colors.muted)
                            Text(entry.on.joined(separator: ", ")).font(LBFont.japanese(14, weight: .medium))
                        }
                    }
                    if !entry.kun.isEmpty {
                        GridRow {
                            Text("Japanese reading").foregroundStyle(colors.muted)
                            Text(entry.kun.joined(separator: ", ")).font(LBFont.japanese(14, weight: .medium))
                        }
                    }
                }
                .font(.system(size: 14))
            }

            if let paths = entry.strokePaths, !paths.isEmpty {
                StrokeOrder(paths: paths)
                    .padding(.top, 18)
                    .accessibilityElement()
                    .accessibilityLabel("Stroke order, \(paths.count) strokes")
                    .accessibilityIdentifier("stroke-order")
            }

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 9) {
                if let radical = entry.radical {
                    GridRow {
                        Text("Radical").foregroundStyle(colors.muted)
                        HStack(spacing: 6) {
                            Text(radical.char).font(LBFont.japanese(16, weight: .semibold))
                            Text(radical.meaning).fontWeight(.medium)
                        }
                    }
                }
                if let strokes = entry.strokes {
                    GridRow {
                        Text("Strokes").foregroundStyle(colors.muted)
                        Text("\(strokes)").fontWeight(.medium).monospacedDigit()
                    }
                }
                GridRow {
                    Text("How common").foregroundStyle(colors.muted)
                    Text(entry.frequency.map { "No. \($0.formatted()) of the 2,500 most used" } ?? "Not in the 2,500 most used")
                        .fontWeight(.medium)
                        .accessibilityIdentifier("kanji-frequency")
                }
                if let parts = entry.partOf, !parts.isEmpty {
                    GridRow(alignment: .firstTextBaseline) {
                        Text("Part of").foregroundStyle(colors.muted)
                        Text(parts.joined(separator: " "))
                            .font(LBFont.japanese(17, weight: .medium))
                            .accessibilityIdentifier("kanji-part-of")
                    }
                }
            }
            .font(.system(size: 15))
            .padding(.top, 18)

            if let examples = entry.examples, !examples.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Words with \(entry.char)").font(.system(size: 15, weight: .semibold))
                    ForEach(examples, id: \.self) { example in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(example.word).font(LBFont.japanese(17, weight: .semibold))
                            Text(example.reading)
                                .font(LBFont.japanese(14, weight: .regular))
                                .foregroundStyle(colors.muted)
                            Text(example.meaning).font(.system(size: 15))
                        }
                    }
                }
                .padding(.top, 18)
                .accessibilityIdentifier("kanji-examples")
            }
        }
    }
}

/// Every line of the clip, each word tappable, the line holding the selected word in ink and the
/// others muted. A tap on a word in another line selects it there. The bundled clips have three
/// lines at most, which fit; a clip whose lines run past `maxHeight` scrolls, opening on the
/// current line.
private struct LineStrip: View {
    @Environment(\.dictionaryColors) private var colors
    let clip: Clip
    let selected: Int
    let onSelect: (Int) -> Void

    /// Three one-row lines, or one line and a two-row one.
    private let maxHeight: CGFloat = 140

    var body: some View {
        let lines = clip.sentenceLines
        let current = lines.firstIndex { $0.from <= selected && selected < $0.to } ?? 0
        let all = VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                self.line(line, isCurrent: index == current).id(index)
            }
        }
        ViewThatFits(in: .vertical) {
            all
            ScrollViewReader { proxy in
                ScrollView(.vertical) { all }
                    .scrollIndicators(.hidden)
                    .onAppear { proxy.scrollTo(current, anchor: .top) }
            }
        }
        .frame(maxHeight: maxHeight)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    private func line(_ line: ClipLine, isCurrent: Bool) -> some View {
        let range = line.from..<min(line.to, clip.tokens.count)
        return FlowLayout(spacing: 0, lineSpacing: 2) {
            // Wrap punctuation with its word so a comma never gets a row of its own.
            ForEach(range.filter { $0 == line.from || clip.tokens[$0].word != nil }, id: \.self) { index in
                let token = clip.tokens[index]
                let punctuation = clip.tokens[(index + 1)..<range.upperBound].prefix { $0.word == nil }
                let word = Text(token.plain + punctuation.map(\.plain).joined())
                    .font(LBFont.japanese(20, weight: .bold))
                    .foregroundStyle(isCurrent ? colors.text : colors.muted)
                    .padding(.horizontal, 3)
                    .padding(.vertical, 2)
                    .background(index == selected ? LBColor.accent.opacity(0.16) : .clear,
                                in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                // Punctuation has no entry, so only words are buttons.
                if token.word != nil {
                    Button { onSelect(index) } label: { word }
                        .buttonStyle(.plain)
                        .accessibilityLabel(token.plain)
                        .accessibilityAddTraits(index == selected ? .isSelected : [])
                } else {
                    word.accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The four tabs on a gray track, the chosen one in ink.
private struct TabTrack: View {
    @Environment(\.dictionaryColors) private var colors
    @Binding var selection: DictionaryEntry.Tab

    var body: some View {
        HStack(spacing: 3) {
            ForEach(DictionaryEntry.Tab.allCases) { tab in
                Button {
                    withAnimation(LBMotion.press) { selection = tab }
                } label: {
                    Text(tab.rawValue)
                        .font(.system(size: 13, weight: tab == selection ? .semibold : .medium))
                        .foregroundStyle(tab == selection ? colors.background : colors.text)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(tab == selection ? colors.text : .clear,
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tab == selection ? .isSelected : [])
            }
        }
        .padding(.horizontal, 3)
        .background(colors.row, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}

/// Five bars for how common a word is, more filled for commoner words.
private struct CommonBars: View {
    @Environment(\.dictionaryColors) private var colors
    let filled: Int

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2)
                    .fill(index < filled ? colors.text : colors.text.opacity(0.22))
                    .frame(width: 4, height: 12)
            }
        }
        .accessibilityHidden(true)
    }
}

/// "I know this word": sets the word to the top level. Once it is there the button says so.
private struct KnowButton: View {
    @Environment(\.dictionaryColors) private var colors
    @Environment(AppModel.self) private var app
    let wordID: String
    let clipID: String

    var body: some View {
        let known = (app.levelOf(wordID) ?? 0) >= StudyRules.topLevel
        Button {
            Haptics.tap()
            app.markKnown(wordID, in: clipID)
        } label: {
            Text(known ? "You know this one" : "I know this word")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(known ? colors.muted : colors.text)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(colors.row, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .disabled(known)
        .accessibilityIdentifier("know-word")
    }
}
