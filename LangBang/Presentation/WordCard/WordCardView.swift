import SwiftUI

/// The word card on the Saved tab, set like TunnelVision's habit sheet: a dark sheet with grouped
/// rows. The feed uses `FloatingWordCard` instead, since its subtitles already show the line. The word, how it sounds, what it means here, how common it is, the line it came
/// from, one more example and the sentence's shape. A white Save pill and a quieter "I know this".
struct WordCardView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let selection: CardSelection
    let model: FeedViewModel?
    /// Set when the card opens from the Saved list, where there is no feed player.
    var preview: ClipPlayer? = nil

    @State private var showRomaji = false
    @State private var confirmed = false
    @State private var saveTick = 0

    private var word: Word? { selection.token.word.flatMap { app.library.words[$0] } }

    var body: some View {
        ZStack {
            LBColor.sheet.ignoresSafeArea()
            if let word {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        header(word)
                            .padding(.bottom, 6)
                        meaning(word)
                        CardRow(title: "In the clip") {
                            SentenceLine(clip: selection.clip, highlight: selection.tokenIndex)
                        }
                        if let example = word.example {
                            CardRow(title: "One more example") {
                                VStack(alignment: .leading, spacing: 6) {
                                    FuriganaText(example.jp, size: 19, weight: .medium, color: LBColor.text,
                                                 rubyColor: LBColor.textMuted)
                                    Text(example.en)
                                        .font(LBFont.body)
                                        .foregroundStyle(LBColor.textMuted)
                                }
                            }
                        }
                        CardRow {
                            SentenceShapeStrip(clip: selection.clip, highlight: selection.tokenIndex)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 24)
                    .padding(.bottom, 16)
                }
                .scrollIndicators(.hidden)
                .safeAreaInset(edge: .bottom) { actions(word) }
            }
            if confirmed {
                ConfirmBadge(title: "Saved. It'll come back.")
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .presentationDetents([.fraction(0.6), .large])
        .presentationBackground(LBColor.sheet)
        .presentationCornerRadius(32)
        .presentationDragIndicator(.visible)
        .onAppear { showRomaji = app.level == .new }
    }

    // MARK: Sections

    private func header(_ word: Word) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                FuriganaText(word.lemma, size: 46, weight: .bold, color: LBColor.text, rubyColor: LBColor.textMuted)
                    .accessibilityLabel(word.written)
                Button {
                    withAnimation(LBMotion.press) { showRomaji.toggle() }
                } label: {
                    Text(showRomaji ? word.romaji : "Show romaji")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(LBColor.textMuted)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(LBColor.sheetRow, in: Capsule())
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("romaji-toggle")
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                CardIconButton(icon: .hear, label: "Play word") {
                    Speaker.shared.say(word.reading)
                }
                CardIconButton(icon: .watch, label: "Play it in the clip") {
                    if let model { model.playSnippet(selection) } else {
                        preview?.playSnippet(from: selection.token.start - 0.15, to: selection.token.end + 0.2)
                    }
                }
            }
            .padding(.top, 18)
        }
        .padding(.horizontal, 4)
    }

    private func meaning(_ word: Word) -> some View {
        CardRow {
            VStack(alignment: .leading, spacing: 10) {
                Text(selection.token.meaningHere ?? word.meanings[0])
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(LBColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("meaning-here")
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(word.pos)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(LBColor.text)
                        .padding(.horizontal, 8)
                        .frame(height: 22)
                        .background(Color.white.opacity(0.1), in: Capsule())
                    Text(word.meanings.joined(separator: "; "))
                        .font(LBFont.body)
                        .foregroundStyle(LBColor.textMuted)
                }
                FrequencyMeter(band: word.band)
            }
        }
    }

    private func actions(_ word: Word) -> some View {
        let saved = app.savedWord(word.id) != nil
        return VStack(spacing: 4) {
            Button {
                guard !saved, let model else { return }
                model.save(selection)
                withAnimation(LBMotion.pop) { confirmed = true }
                saveTick += 1
                Haptics.bang()
                Task {
                    try? await Task.sleep(for: .milliseconds(650))
                    dismiss()
                }
            } label: {
                Label { Text(saved ? "Saved" : "Save word") } icon: { LBIcon.saved.image(18) }
            }
            .buttonStyle(PrimaryPillStyle(bang: true))
            .disabled(saved || model == nil)
            .bangBurst(trigger: saveTick, pieces: 16, reach: 150)
            .accessibilityIdentifier("save-word")

            if model != nil {
                Button {
                    model?.markKnown(selection)
                    dismiss()
                } label: {
                    Text("I know this")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(LBColor.textMuted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("know-word")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .background(LBColor.sheet)
    }
}

// MARK: - Pieces

/// A grouped row on the sheet, the same gray card TunnelVision uses for Progress and Momentum.
private struct CardRow<Content: View>: View {
    var title: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(LBColor.textMuted)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(LBColor.sheetRow.opacity(0.7), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// How common the word is, as five bars and a band. Tells the learner whether it's worth saving.
private struct FrequencyMeter: View {
    let band: FrequencyBand

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 3) {
                ForEach(0..<5, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(index < band.bars ? LBColor.text : Color.white.opacity(0.15))
                        .frame(width: 5, height: CGFloat(8 + index * 3))
                }
            }
            .frame(height: 20, alignment: .bottom)
            Text(band.label)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(LBColor.text)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The clip's line with the word highlighted, and its English under it.
struct SentenceLine: View {
    let clip: Clip
    let highlight: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            FlowLayout(spacing: 0, lineSpacing: 4) {
                ForEach(Array(clip.tokens.enumerated()), id: \.offset) { index, token in
                    FuriganaText(token.text, size: 20, weight: index == highlight ? .bold : .regular,
                                 color: LBColor.text, rubyColor: LBColor.textMuted)
                        .padding(.horizontal, index == highlight ? 3 : 0)
                        .background(alignment: .bottom) {
                            if index == highlight {
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(LBColor.highlighter)
                                    .frame(height: 24)
                            }
                        }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            Text(clip.english)
                .font(LBFont.body)
                .foregroundStyle(LBColor.textMuted)
        }
    }
}

private struct CardIconButton: View {
    let icon: LBIcon
    let label: String
    let action: () -> Void
    @State private var presses = 0

    var body: some View {
        Button {
            presses += 1
            action()
        } label: {
            icon.image(20)
                .iconPress(icon, trigger: presses)
                .foregroundStyle(LBColor.text)
                .frame(width: 44, height: 44)
                .glassEffect(cornerRadius: 22, tint: .white.opacity(0.08), isInteractive: true)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }
}
