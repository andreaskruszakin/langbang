import SwiftUI

// Three word card variants for the pick, mounted beside the real `WordCardView`, which stays as it
// is until Andreas chooses. `-cardVariant a|b|c` picks one in the feed; without it nothing changes.
// They answer two questions from the crit on 08-12-2026:
//   1. How might we show the word in its sentence first, with no dragging?
//   2. How might we give one meaning, the one that fits this clip, and nothing competing with it?
// All three read the same things: the word, its meaning in this clip, and the clip's line.

enum WordCardVariant: String {
    /// The clip's line on top, then the word and its one meaning. Dictionary detail folds away.
    case sentenceFirst = "a"
    /// The meaning for this clip is the headline; a shorter sheet keeps the person in view.
    case answerFirst = "b"
    /// No sheet: a small card over the paused clip, above the real subtitles.
    case onVideo = "c"
}

/// What every variant shows, worked out once so none is wired better than another.
private struct CardFacts {
    let word: Word
    let meaning: String
    /// The word's other senses, without the one already shown.
    let otherMeanings: [String]

    init?(_ selection: CardSelection, library: ContentLibrary) {
        guard let id = selection.token.word, let word = library.words[id] else { return nil }
        self.word = word
        let meaning = selection.token.meaningHere ?? word.meanings[0]
        self.meaning = meaning
        otherMeanings = word.meanings.filter { $0 != meaning }
    }
}

/// Save and "I know this", the same in every variant: the red pill saves with the burst and the
/// thump, then the card closes.
private struct CardActions: View {
    @Environment(AppModel.self) private var app
    let selection: CardSelection
    let model: FeedViewModel
    let close: () -> Void
    var inline = false
    @State private var tick = 0
    @State private var confirmed = false

    var body: some View {
        let saved = selection.token.word.map { app.savedWord($0) != nil } ?? false
        let layout = inline ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 4))
        layout {
            Button {
                guard !saved else { return }
                model.save(selection)
                tick += 1
                Haptics.bang()
                withAnimation(LBMotion.pop) { confirmed = true }
                Task {
                    try? await Task.sleep(for: .milliseconds(650))
                    close()
                }
            } label: {
                Label(saved || confirmed ? "Saved" : "Save word",
                      systemImage: saved || confirmed ? "checkmark.circle.fill" : "plus.circle.fill")
            }
            .buttonStyle(PrimaryPillStyle(bang: true))
            .disabled(saved)
            .bangBurst(trigger: tick, pieces: 16, reach: 150)
            .accessibilityIdentifier("save-word")

            Button {
                model.markKnown(selection)
                close()
            } label: {
                Text("I know this")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(inline ? LBColor.text : LBColor.textMuted)
                    .frame(maxWidth: inline ? 130 : .infinity)
                    .frame(height: inline ? 54 : 40)
                    .background(inline ? LBColor.sheetRow : .clear, in: Capsule())
            }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier("know-word")
        }
    }
}

/// "Hear it": plays the word from the clip, in the speaker's own voice.
private struct HearItButton: View {
    let selection: CardSelection
    let model: FeedViewModel

    var body: some View {
        Button { model.playSnippet(selection) } label: {
            Label("Hear it", systemImage: "speaker.wave.2.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(LBColor.text)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(LBColor.sheetRow, in: Capsule())
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("hear-it")
    }
}

// MARK: - A: Sentence on top

struct WordCardSentenceFirst: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let selection: CardSelection
    let model: FeedViewModel
    @State private var more = false

    var body: some View {
        ZStack {
            LBColor.sheet.ignoresSafeArea()
            if let facts = CardFacts(selection, library: app.library) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        SentenceLine(clip: selection.clip, highlight: selection.tokenIndex)
                        HStack(alignment: .center, spacing: 14) {
                            FuriganaText(facts.word.lemma, size: 34, weight: .bold, color: LBColor.text,
                                         rubyColor: LBColor.textMuted)
                                .accessibilityLabel(facts.word.written)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(facts.meaning)
                                    .font(.system(size: 19, weight: .semibold))
                                    .foregroundStyle(LBColor.text)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("meaning-here")
                                Text(facts.word.romaji)
                                    .font(.system(size: 14))
                                    .foregroundStyle(LBColor.textMuted)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .background(LBColor.sheetRow.opacity(0.7), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        HearItButton(selection: selection, model: model)
                        details(facts)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 28)
                    .padding(.bottom, 16)
                }
                .scrollIndicators(.hidden)
                .safeAreaInset(edge: .bottom) {
                    CardActions(selection: selection, model: model, close: { dismiss() })
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .background(LBColor.sheet)
                }
            }
        }
        .presentationDetents([.fraction(0.6), .large])
        .presentationBackground(LBColor.sheet)
        .presentationCornerRadius(32)
        .presentationDragIndicator(.visible)
    }

    /// The dictionary, folded: other senses, word type, how common, one more example.
    private func details(_ facts: CardFacts) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(LBMotion.arrive) { more.toggle() }
            } label: {
                HStack {
                    Text("More about this word")
                        .font(.system(size: 15, weight: .medium))
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .rotationEffect(.degrees(more ? 180 : 0))
                }
                .foregroundStyle(LBColor.textMuted)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if more {
                VStack(alignment: .leading, spacing: 8) {
                    if !facts.otherMeanings.isEmpty {
                        Text("Also means " + facts.otherMeanings.joined(separator: ", "))
                    }
                    Text("\(facts.word.pos.capitalized), \(facts.word.band.label.lowercased())")
                    if let example = facts.word.example {
                        FuriganaText(example.jp, size: 17, weight: .medium, color: LBColor.text, rubyColor: LBColor.textMuted)
                        Text(example.en)
                    }
                }
                .font(LBFont.body)
                .foregroundStyle(LBColor.textMuted)
                .transition(.opacity)
            }
        }
    }
}

// MARK: - B: The answer first

struct WordCardAnswerFirst: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let selection: CardSelection
    let model: FeedViewModel

    var body: some View {
        ZStack {
            LBColor.sheet.ignoresSafeArea()
            if let facts = CardFacts(selection, library: app.library) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(facts.meaning)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(LBColor.text)
                        .lineLimit(3)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("meaning-here")
                    HStack(alignment: .lastTextBaseline, spacing: 10) {
                        FuriganaText(facts.word.lemma, size: 24, weight: .bold, color: LBColor.accentText,
                                     rubyColor: LBColor.textMuted)
                            .accessibilityLabel(facts.word.written)
                        Text(facts.word.romaji)
                            .font(.system(size: 15))
                            .foregroundStyle(LBColor.textMuted)
                        Spacer(minLength: 0)
                        HearItButton(selection: selection, model: model)
                    }
                    Rectangle().fill(LBColor.hairline).frame(height: 1)
                    SentenceLine(clip: selection.clip, highlight: selection.tokenIndex)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    CardActions(selection: selection, model: model, close: { dismiss() })
                }
                .padding(.horizontal, 20)
                .padding(.top, 28)
                .padding(.bottom, 8)
            }
        }
        .presentationDetents([.fraction(0.52)])
        .presentationBackground(LBColor.sheet)
        .presentationCornerRadius(32)
        .presentationDragIndicator(.visible)
    }
}

// MARK: - C: Stays on the video

/// A card over the paused clip. The subtitles under it already show the line with the word marked,
/// so the card carries only the word, its meaning here and the two answers. Tap outside to close.
struct WordCardOnVideo: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let selection: CardSelection
    let model: FeedViewModel
    @State private var shown = false

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(shown ? 0.25 : 0)
                .ignoresSafeArea()
                .onTapGesture { close() }
                .accessibilityHidden(true)
            if let facts = CardFacts(selection, library: app.library) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        FuriganaText(facts.word.lemma, size: 38, weight: .bold, color: LBColor.text,
                                     rubyColor: LBColor.textMuted)
                            .accessibilityLabel(facts.word.written)
                        Spacer(minLength: 8)
                        HearItButton(selection: selection, model: model)
                    }
                    Text(facts.meaning)
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(LBColor.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("meaning-here")
                    Text("\(facts.word.romaji), \(facts.word.band.label.lowercased())")
                        .font(.system(size: 14))
                        .foregroundStyle(LBColor.textMuted)
                    CardActions(selection: selection, model: model, close: close, inline: true)
                        .padding(.top, 4)
                }
                .padding(18)
                .background(LBColor.sheet.opacity(0.94), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color.white.opacity(0.1)))
                .padding(.horizontal, DSSpacing.screenPadding)
                .padding(.top, 96)
                .scaleEffect(shown || reduceMotion ? 1 : 0.94, anchor: .bottom)
                .opacity(shown ? 1 : 0)
                .accessibilityAddTraits(.isModal)
            }
        }
        .onAppear { withAnimation(LBMotion.arrive) { shown = true } }
    }

    private func close() {
        withAnimation(LBMotion.leave) { shown = false }
        Task {
            try? await Task.sleep(for: .milliseconds(160))
            model.card = nil
            model.cardDismissed()
        }
    }
}
