import SwiftUI

/// Grow the paper from the tapped chip without resizing the player or reflowing text.
struct WordExpansion: Transition {
    let origin: CGRect?
    let size: CGSize

    func body(content: Content, phase: TransitionPhase) -> some View {
        let chip = phase.isIdentity ? nil : origin
        return content
            .opacity(phase.isIdentity ? 1 : 0)
            .background(LBColor.paperCard, in: LBFeed.panelShape)
            .visualEffect { [size, inset = LBFeed.panelInset] view, proxy in
                let card = proxy.size
                return view
                    .scaleEffect(x: (chip?.width ?? card.width) / max(1, card.width),
                                 y: (chip?.height ?? card.height) / max(1, card.height))
                    .offset(x: chip.map { $0.midX - size.width / 2 } ?? 0,
                            y: chip.map { $0.midY - (size.height - inset - card.height / 2) } ?? 0)
            }
    }
}

struct SpokenWordPreview: View {
    @Environment(AppModel.self) private var app
    @Environment(\.cardsStill) private var reduceMotion
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let selection: DictionarySelection
    @State private var hears = 0

    private var clip: Clip { selection.clip }
    private var token: Token { clip.tokens[selection.tokenIndex] }
    private var word: Word? { token.word.flatMap { app.library.words[$0] } }
    private var line: ClipLine? { clip.line(of: selection.tokenIndex) }
    private var neighbours: (previous: Int?, next: Int?) {
        guard let line else { return (nil, nil) }
        let indices = clip.tokens.indices.filter {
            line.from <= $0 && $0 < line.to && clip.tokens[$0].word != nil
        }
        return (indices.last { $0 < selection.tokenIndex }, indices.first { $0 > selection.tokenIndex })
    }

    private var meaning: String {
        if let gloss = token.gloss, !gloss.isEmpty, !gloss.hasPrefix("(") { return gloss }
        return token.meaningHere ?? word?.meanings.first ?? token.gloss ?? "See the sentence in the dictionary"
    }

    private var note: String? {
        if let note = token.previewNote { return note }
        if let form = token.form { return "\(form.rule) (\(form.label))" }
        guard let grammar = line?.grammar, let part = grammar.part(holding: selection.tokenIndex) else { return nil }
        let text = grammar.parts[part].note
        return text.count <= 80 ? text : nil
    }

    var body: some View {
        let adjacent = neighbours
        VStack(spacing: 10) {
            Capsule().fill(LBColor.paperInk.opacity(0.2)).frame(width: 34, height: 4)
            HStack(spacing: 0) {
                arrow(previous: true, index: adjacent.previous)
                VStack(spacing: 4) {
                    Text(token.romaji ?? token.reading)
                        .font(LBFont.body)
                        .foregroundStyle(LBColor.cardMuted)
                    Text(token.plain)
                        .font(LBFont.japanese(33, weight: .semibold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.65)
                        .accessibilityIdentifier("spoken-word")
                    Text(meaning)
                        .font(.system(size: 19, weight: .medium))
                        .accessibilityIdentifier("spoken-meaning")
                }
                .frame(maxWidth: .infinity)
                .id(selection.id)
                arrow(previous: false, index: adjacent.next)
            }
            if let note {
                Text(note)
                    .font(.system(size: 14))
                    .foregroundStyle(LBColor.cardMuted)
                    .padding(.horizontal, 14)
            }
            footer
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(LBColor.paperInk)
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .fixedSize(horizontal: false, vertical: true)
        .buttonStyle(PressStyle())
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 16).onEnded { drag in
            let delta = drag.translation
            // A fast flick across a single character can be shorter than the word is tall.
            let projected = drag.predictedEndTranslation
            if delta.height > abs(delta.width), max(delta.height, projected.height) > 24 {
                model.closePreview()
            } else if abs(delta.width) > abs(delta.height), max(abs(delta.width), abs(projected.width)) > 32 {
                move(to: delta.width < 0 ? adjacent.next : adjacent.previous)
            }
        })
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: selection.id)
        .onChange(of: selection.id) { WordVoice.shared.stop() }
        .onDisappear { WordVoice.shared.stop() }
        .accessibilityAction(.escape) { model.closePreview() }
    }

    private func move(to index: Int?) {
        if let index { model.openDictionary(tokenIndex: index, in: page) }
    }

    private func arrow(previous: Bool, index: Int?) -> some View {
        Button { move(to: index) } label: {
            Image(systemName: previous ? "chevron.left" : "chevron.right")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(LBColor.cardMuted)
                .frame(width: 44, height: 70)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(previous ? "Previous word" : "Next word")
        .disabled(index == nil)
        .opacity(index == nil ? 0.2 : 1)
    }

    private var footer: some View {
        HStack(spacing: 4) {
            Button { model.dictionary = selection } label: {
                HStack(spacing: 4) {
                    Text("Full dictionary")
                    Image(systemName: "chevron.right").font(.system(size: 12))
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("full-dictionary")
            Spacer(minLength: 0)
            Button {
                hears += 1
                WordVoice.shared.say(token.reading, meaning: meaning)
            } label: {
                LBIcon.hear.image(18)
                    .iconPress(.hear, trigger: hears)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Hear it")
            .accessibilityIdentifier("dictionary-hear")
            Button(action: model.closePreview) {
                Text("Done").fontWeight(.semibold)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("close-preview")
        }
        .font(.system(size: 15, weight: .medium))
        .padding(.horizontal, 10)
    }
}
