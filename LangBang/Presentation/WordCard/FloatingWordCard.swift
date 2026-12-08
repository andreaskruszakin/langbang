import SwiftUI

/// The word card in the feed: a compact card floating just above the tab bar, over the paused clip.
/// The subtitle line with the word marked stays in view above it, so the card carries only the word,
/// its one meaning in this clip, a way to hear it, and the two answers, with Save where the thumb
/// already is. Tap outside to close. Picked as variant D on 08-12-2026 over a sheet, a card at the
/// top, a one-line capsule and bare type; the stills are in Docs/langbang/screens/word-card/.
/// The Saved tab keeps `WordCardView`, a sheet, since there is no clip behind it there.
struct FloatingWordCard: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let selection: CardSelection
    let model: FeedViewModel
    @State private var shown = false
    @State private var tick = 0
    @State private var confirmed = false

    private var word: Word? { selection.token.word.flatMap { app.library.words[$0] } }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(shown ? 0.2 : 0)
                .ignoresSafeArea()
                .onTapGesture { close() }
                .accessibilityHidden(true)
            if let word {
                card(word)
                    .padding(.horizontal, 10)
                    // Clear of the floating tab bar.
                    .padding(.bottom, 92)
                    .scaleEffect(shown || reduceMotion ? 1 : 0.94, anchor: .bottom)
                    .offset(y: shown || reduceMotion ? 0 : 8)
                    .opacity(shown ? 1 : 0)
                    .accessibilityAddTraits(.isModal)
                    .accessibilityAction(.escape) { close() }
            }
        }
        .onAppear { withAnimation(LBMotion.arrive) { shown = true } }
    }

    private func card(_ word: Word) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                FuriganaText(word.lemma, size: 30, weight: .bold, color: LBColor.text, rubyColor: LBColor.textMuted)
                    .accessibilityLabel(word.written)
                VStack(alignment: .leading, spacing: 2) {
                    Text(selection.token.meaningHere ?? word.meanings[0])
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(LBColor.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("meaning-here")
                    Text(word.romaji)
                        .font(.system(size: 13))
                        .foregroundStyle(LBColor.textMuted)
                }
                Spacer(minLength: 0)
                Button { model.playSnippet(selection) } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(LBColor.text)
                        .frame(width: 40, height: 40)
                        .background(LBColor.sheetRow, in: Circle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Hear it")
                .accessibilityIdentifier("hear-it")
            }
            actions(word)
        }
        .padding(16)
        .background(LBColor.sheet.opacity(0.96), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color.white.opacity(0.1)))
        .overlay {
            if confirmed {
                ConfirmBadge(title: "Saved. It'll come back.")
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
    }

    private func actions(_ word: Word) -> some View {
        let saved = app.savedWord(word.id) != nil
        return HStack(spacing: 10) {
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
                Label(saved ? "Saved" : "Save word", systemImage: saved ? "checkmark.circle.fill" : "plus.circle.fill")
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
                    .foregroundStyle(LBColor.text)
                    .frame(width: 130, height: 54)
                    .background(LBColor.sheetRow, in: Capsule())
            }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier("know-word")
        }
    }

    /// Plays the leave, then tells the feed the card is gone so the clip picks up again.
    private func close() {
        withAnimation(LBMotion.leave) { shown = false }
        Task {
            try? await Task.sleep(for: .milliseconds(160))
            model.card = nil
            model.cardDismissed()
        }
    }
}
