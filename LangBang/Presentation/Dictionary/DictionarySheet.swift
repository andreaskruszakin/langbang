import SwiftUI

/// The dictionary, a paper sheet over the paused clip. On top, the clip's line with the tapped
/// word tinted and the next line under it; a tap on another word swaps the entry without closing
/// the sheet. Four tabs: Meaning, 日本語, Kanji and Grammar. "I know this word" sits at the bottom
/// of Meaning. The feed and Your words both open it. The hear button says the word as the
/// dictionary writes it, then its meaning, in Fumi's voice.
struct DictionarySheet: View {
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
        .padding(.top, 14)
        .foregroundStyle(LBColor.paperInk)
        .font(.system(size: 15))
        .presentationDetents([.fraction(0.7), .large])
        .presentationCornerRadius(30)
        .presentationBackground(LBColor.paper)
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("dictionary")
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
                    .background(LBColor.paperFill, in: Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Hear it")
            .accessibilityIdentifier("dictionary-hear")
        }
    }

    @ViewBuilder private var meaning: some View {
        headword
        if let word {
            HStack(spacing: 10) {
                if word.reading != word.written {
                    Text(word.reading)
                        .font(LBFont.japanese(17, weight: .regular))
                        .foregroundStyle(LBColor.paperInk)
                }
                Text(word.romaji)
            }
            .font(.system(size: 14))
            .foregroundStyle(LBColor.paperMuted)
            .padding(.top, 6)

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 9) {
                GridRow {
                    Text("Kind of word").foregroundStyle(LBColor.paperMuted)
                    Text(word.isName ? "name" : word.pos).fontWeight(.medium)
                }
                GridRow {
                    Text("How common").foregroundStyle(LBColor.paperMuted)
                    HStack(spacing: 8) {
                        Text(word.band.short).fontWeight(.medium)
                        CommonBars(filled: word.band.bars)
                    }
                }
                if let form = token.form {
                    GridRow {
                        Text("In this clip").foregroundStyle(LBColor.paperMuted)
                        Text("\(form.label), \(form.rule)").fontWeight(.medium)
                    }
                }
            }
            .padding(.top, 16)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(word.meanings.enumerated()), id: \.offset) { index, sense in
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text("\(index + 1)")
                            .foregroundStyle(LBColor.paperMuted)
                            .frame(width: 20, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(sense)
                            if index == usedSense(in: word) {
                                Text("How it is used in this clip")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(LBColor.accentOnPaper)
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
                .foregroundStyle(LBColor.paperMuted)
                .padding(.top, 12)
        }
    }

    /// The sense the clip's gloss names, when one of them does.
    private func usedSense(in word: Word) -> Int? {
        guard let gloss = token.gloss?.lowercased(), !gloss.isEmpty else { return nil }
        return word.meanings.firstIndex { $0.lowercased().contains(gloss) }
    }

    @ViewBuilder private var japanese: some View {
        headword
        if let definition = word?.definitionJa {
            Text(definition)
                .font(LBFont.japanese(17, weight: .regular))
                .lineSpacing(5)
                .padding(.top, 12)
        } else {
            Text("No Japanese definition for this word yet.")
                .foregroundStyle(LBColor.paperMuted)
                .padding(.top, 12)
        }
        if let example = word?.example {
            VStack(alignment: .leading, spacing: 4) {
                Text(example.jp).font(LBFont.japanese(16, weight: .medium))
                Text(example.en).foregroundStyle(LBColor.paperMuted)
            }
            .padding(.top, 18)
        }
    }

    @ViewBuilder private var kanji: some View {
        if let entries = word?.kanji, !entries.isEmpty {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(entries, id: \.char) { entry in
                    HStack(alignment: .top, spacing: 14) {
                        Text(entry.char)
                            .font(LBFont.japanese(46, weight: .semibold))
                            .frame(width: 72, height: 72)
                            .background(LBColor.paperFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 5) {
                            GridRow {
                                Text("Means").foregroundStyle(LBColor.paperMuted)
                                Text(entry.meaning).fontWeight(.medium)
                            }
                            if !entry.on.isEmpty {
                                GridRow {
                                    Text("Chinese reading").foregroundStyle(LBColor.paperMuted)
                                    Text(entry.on.joined(separator: ", ")).font(LBFont.japanese(14, weight: .medium))
                                }
                            }
                            if !entry.kun.isEmpty {
                                GridRow {
                                    Text("Japanese reading").foregroundStyle(LBColor.paperMuted)
                                    Text(entry.kun.joined(separator: ", ")).font(LBFont.japanese(14, weight: .medium))
                                }
                            }
                        }
                        .font(.system(size: 14))
                    }
                }
            }
        } else {
            headword
            Text("No kanji in this word. It is written in kana.")
                .foregroundStyle(LBColor.paperMuted)
                .padding(.top, 12)
        }
    }

    @ViewBuilder private var grammar: some View {
        let line = clip.line(of: tokenIndex) ?? clip.sentenceLines[0]
        FlowLayout(spacing: 6, lineSpacing: 6) {
            ForEach(line.from..<min(line.to, clip.tokens.count), id: \.self) { index in
                Text(clip.tokens[index].plain)
                    .font(LBFont.japanese(19, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(index == tokenIndex ? LBColor.accent.opacity(0.16) : LBColor.paperFill,
                                in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
        }
        VStack(alignment: .leading, spacing: 4) {
            Text("The whole line").font(.system(size: 13, weight: .semibold)).foregroundStyle(LBColor.paperMuted)
            Text(line.english).font(.system(size: 16))
        }
        .padding(.top, 18)
        VStack(alignment: .leading, spacing: 4) {
            Text(token.plain).font(LBFont.japanese(14, weight: .bold)).foregroundStyle(LBColor.paperMuted)
            Text(word?.grammar ?? "Nothing to note on how this word is used yet.")
                .font(.system(size: 16))
                .foregroundStyle(word?.grammar == nil ? LBColor.paperMuted : LBColor.paperInk)
                .lineSpacing(2)
        }
        .padding(.top, 16)
    }
}

/// The clip's line with every word tappable, the selected one tinted, and the next line muted.
private struct LineStrip: View {
    let clip: Clip
    let selected: Int
    let onSelect: (Int) -> Void

    var body: some View {
        let lines = clip.sentenceLines
        let current = lines.firstIndex { $0.from <= selected && selected < $0.to } ?? 0
        VStack(alignment: .leading, spacing: 7) {
            FlowLayout(spacing: 0, lineSpacing: 2) {
                ForEach(lines[current].from..<min(lines[current].to, clip.tokens.count), id: \.self) { index in
                    let token = clip.tokens[index]
                    Text(token.plain)
                        .font(LBFont.japanese(20, weight: .bold))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(index == selected ? LBColor.accent.opacity(0.16) : .clear,
                                    in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .contentShape(Rectangle())
                        .onTapGesture { if token.word != nil { onSelect(index) } }
                        .accessibilityAddTraits(token.word != nil ? .isButton : [])
                }
            }
            if current + 1 < lines.count {
                let next = lines[current + 1]
                Text(clip.tokens[next.from..<min(next.to, clip.tokens.count)].map(\.plain).joined())
                    .font(LBFont.japanese(16, weight: .semibold))
                    .foregroundStyle(LBColor.paperMuted)
                    .opacity(0.75)
                    .lineLimit(1)
                    .padding(.leading, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }
}

/// The four tabs on a gray track, the chosen one in ink.
private struct TabTrack: View {
    @Binding var selection: DictionarySheet.Tab

    var body: some View {
        HStack(spacing: 3) {
            ForEach(DictionarySheet.Tab.allCases) { tab in
                Button {
                    withAnimation(LBMotion.press) { selection = tab }
                } label: {
                    Text(tab.rawValue)
                        .font(.system(size: 13, weight: tab == selection ? .semibold : .medium))
                        .foregroundStyle(tab == selection ? LBColor.paper : LBColor.paperMuted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background(tab == selection ? LBColor.paperInk : .clear,
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tab == selection ? .isSelected : [])
            }
        }
        .padding(3)
        .background(LBColor.paperFill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}

/// Five bars for how common a word is, more filled for commoner words.
private struct CommonBars: View {
    let filled: Int

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2)
                    .fill(index < filled ? LBColor.paperInk : LBColor.paperPip)
                    .frame(width: 4, height: 12)
            }
        }
        .accessibilityHidden(true)
    }
}

/// "I know this word": sets the word to the top level. Once it is there the button says so.
private struct KnowButton: View {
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
                .foregroundStyle(known ? LBColor.paperMuted : LBColor.paperInk)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(LBColor.paperFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .disabled(known)
        .accessibilityIdentifier("know-word")
    }
}
