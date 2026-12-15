import SwiftUI

/// One sheet of paper, clipped to the word, the preview or the inside of the clip.
struct WordPanel: View {
    @Environment(\.cardsStill) private var still
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let selection: DictionarySelection
    let origin: CGRect?
    let visible: Bool
    let close: () -> Void
    @State private var previewHeight: CGFloat = 0
    @State private var wordCenter: CGFloat = 0

    var body: some View {
        let expanded = model.dictionaryExpanded
        ZStack(alignment: .bottom) {
            if expanded {
                VStack(spacing: 0) {
                    HStack {
                        Button(action: back) {
                            Label("Back", systemImage: "chevron.left")
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityLabel("Back to word")
                        Spacer()
                        Button(action: close) {
                            Text("Done").fontWeight(.semibold).frame(minWidth: 44, minHeight: 44)
                        }
                    }
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(LBColor.paperInk)
                    .buttonStyle(PressStyle())
                    .padding(.horizontal, 16)
                    .contentShape(Rectangle())
                    .gesture(DragGesture().onEnded { if $0.translation.height > 30 { back() } })
                    DictionaryEntry(selection: selection)
                        .environment(\.dictionaryColors, .paper)
                }
                .transition(.opacity)
                .accessibilityAction(.escape, back)
                .onDisappear { WordVoice.shared.stop() }
            } else {
                SpokenWordPreview(model: model, page: page, selection: selection, close: close, wordCenter: $wordCenter)
                    .coordinateSpace(name: "word-preview")
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { previewHeight = $0 }
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .modifier(WordExpansion(origin: origin, previewHeight: previewHeight, wordCenter: wordCenter,
                                open: visible ? 1 : 0, detail: expanded ? 1 : 0))
        .padding(LBFeed.panelInset)
        .animation(still ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: expanded ? 0.32 : 0.26), value: expanded)
    }

    private func back() {
        model.dictionaryExpanded = false
    }
}

/// Reveal the real chip through the last part of the return instead of replacing it in one frame.
private struct WordExpansion: AnimatableModifier {
    let origin: CGRect?
    let previewHeight: CGFloat
    let wordCenter: CGFloat
    var open: CGFloat
    var detail: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(open, detail) }
        set { open = newValue.first; detail = newValue.second }
    }

    func body(content: Content) -> some View {
        GeometryReader { proxy in
            let size = proxy.size
            let height = previewHeight + (size.height - previewHeight) * detail
            let inset = LBFeed.panelInset
            let chip = origin?.offsetBy(dx: -inset, dy: -inset)
                ?? CGRect(x: 0, y: size.height - height, width: size.width, height: height)
            let scale = 1 - open
            let window = LBFeed.panelShape.path(in: CGRect(
                x: chip.minX * scale, y: chip.minY * scale + (size.height - height) * open,
                width: chip.width * scale + size.width * open, height: chip.height * scale + height * open))
            // Keep the Japanese centred on its destination even when a note makes the card taller.
            let shrink = 1 - scale * 0.3
            let distance = (previewHeight - wordCenter) * shrink
            content
                .scaleEffect(shrink, anchor: .bottom)
                .offset(x: scale * (chip.midX - size.width / 2),
                        y: scale * (chip.midY - size.height + distance))
                .opacity(detail > 0 ? open : min(1, open * 2))
                .background(LBColor.paperCard)
                .clipShape(window)
                .contentShape(window)
                .opacity(min(1, open * 3.5))
        }
    }
}

private struct SpokenWordPreview: View {
    @Environment(AppModel.self) private var app
    @Environment(\.cardsStill) private var reduceMotion
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let selection: DictionarySelection
    let close: () -> Void
    @Binding var wordCenter: CGFloat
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
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("word-preview")).midY } action: {
                            wordCenter = $0
                        }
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
                close()
            } else if abs(delta.width) > abs(delta.height), max(abs(delta.width), abs(projected.width)) > 32 {
                move(to: delta.width < 0 ? adjacent.next : adjacent.previous)
            }
        })
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: selection.id)
        .onChange(of: selection.id) { WordVoice.shared.stop() }
        .onDisappear { WordVoice.shared.stop() }
        .accessibilityAction(.escape, close)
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
            Button { model.dictionaryExpanded = true } label: {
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
            Button(action: close) {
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
