import SwiftUI

/// A lookup belongs to the paused sentence. Keep the spoken form here and the
/// headword, other senses and grammar in the full dictionary.
struct SpokenWordPreview: View {
    @Environment(AppModel.self) private var app
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let selection: DictionarySelection
    @State private var hears = 0

    private var clip: Clip { selection.clip }
    private var token: Token { clip.tokens[selection.tokenIndex] }
    private var word: Word? { token.word.flatMap { app.library.words[$0] } }

    private var meaning: String {
        if let gloss = token.gloss, !gloss.isEmpty, !gloss.hasPrefix("(") { return gloss }
        return token.meaningHere ?? word?.meanings.first ?? token.gloss ?? "See the sentence in the dictionary"
    }

    var body: some View {
        VStack(spacing: 0) {
            sentence
            ScrollView {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(token.plain)
                            .font(LBFont.japanese(30, weight: .bold))
                            .accessibilityIdentifier("spoken-word")
                        Text(token.romaji ?? token.reading)
                            .font(.system(size: 16))
                            .foregroundStyle(LBColor.textMuted)
                        Text(meaning)
                            .font(.system(size: 21, weight: .medium))
                            .padding(.top, 5)
                            .accessibilityIdentifier("spoken-meaning")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        hears += 1
                        WordVoice.shared.say(token.reading, meaning: meaning)
                    } label: {
                        LBIcon.hear.image(21)
                            .iconPress(.hear, trigger: hears)
                            .frame(width: 44, height: 44)
                            .background(LBColor.sheetRow, in: Circle())
                    }
                    .accessibilityLabel("Hear it")
                    .accessibilityIdentifier("dictionary-hear")
                }
                .padding(.top, 10)
            }
            .scrollBounceBehavior(.basedOnSize)
            .padding(.horizontal, 20)
            .id(selection.id)
            HStack {
                Button {
                    model.dictionary = selection
                } label: {
                    HStack(spacing: 6) {
                        Text("Full dictionary")
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                    }
                    .frame(height: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("full-dictionary")
                Spacer()
                Button(action: model.closePreview) {
                    Text("Done")
                        .padding(.horizontal, 18)
                        .frame(height: 44)
                        .foregroundStyle(LBColor.onPrimary)
                        .background(LBColor.primary, in: Capsule())
                }
                .accessibilityIdentifier("close-preview")
            }
            .font(.system(size: 16, weight: .medium))
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .buttonStyle(PressStyle())
        .foregroundStyle(LBColor.text)
        .background(LBColor.card)
        .onChange(of: selection.id) { WordVoice.shared.stop() }
        .onDisappear { WordVoice.shared.stop() }
        .accessibilityAction(.escape) { model.closePreview() }
    }

    /// A long line scrolls to the exact occurrence, including repeated words.
    private var sentence: some View {
        let line = clip.line(of: selection.tokenIndex) ?? clip.sentenceLines[0]
        return ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 4) {
                    ForEach(line.from..<min(line.to, clip.tokens.count), id: \.self) { index in
                        let part = clip.tokens[index]
                        if part.word != nil {
                            let selected = selection.tokenIndex == index
                            Button {
                                model.openDictionary(tokenIndex: index, in: page)
                            } label: {
                                Text(part.plain)
                                    .font(LBFont.japanese(17, weight: .medium))
                                    .padding(.horizontal, 10)
                                    .frame(minWidth: 44, minHeight: 44)
                                    .foregroundStyle(selected ? LBColor.onPrimary : LBColor.text)
                                    .background(selected ? LBColor.primary : LBColor.sheetRow,
                                                in: RoundedRectangle(cornerRadius: 12))
                            }
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .id(index)
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
            .onChange(of: selection.tokenIndex, initial: true) { _, index in
                proxy.scrollTo(index, anchor: .center)
            }
        }
        .frame(height: 44)
        .padding(.top, 16)
    }
}
