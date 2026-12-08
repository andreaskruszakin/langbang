import SwiftUI

/// The last step before the feed: a real clip and its sentence. The new word carries the red
/// underline; tapping it plays the word in the clip and opens a small card, the same thing the
/// feed does, so the first tap happens here.
struct TryItStep: View {
    @Environment(AppModel.self) private var app
    @Binding var tapped: Bool
    @State private var player: ClipPlayer?

    private var clip: Clip? { app.library.clip("food-1") ?? app.library.clips.first }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                StepHeading(title: "One new word per clip",
                            subtitle: "It's the one underlined in red. Tap it and the clip waits for you.")
                if let clip {
                    ZStack(alignment: .bottom) {
                        if let player {
                            PlayerLayerView(player: player.player)
                        } else {
                            LBColor.card
                        }
                        LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom)
                        FlowLayout(spacing: 1, lineSpacing: 6) {
                            ForEach(Array(clip.tokens.enumerated()), id: \.offset) { _, token in
                                sampleToken(token, in: clip)
                            }
                        }
                        .padding(16)
                    }
                    .frame(height: 300)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(LBColor.hairline))

                    if tapped, let word = app.library.words[clip.newWord],
                       let token = clip.tokens.first(where: { $0.word == clip.newWord }) {
                        MiniCard(word: word, meaningHere: token.meaningHere)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .onAppear {
            guard player == nil, let clip, let url = app.library.videoURL(for: clip) else { return }
            let player = ClipPlayer(url: url, muted: app.options.muted)
            player.freeze(at: 0.3)
            self.player = player
        }
        .onDisappear { player?.pause() }
    }

    @ViewBuilder private func sampleToken(_ token: Token, in clip: Clip) -> some View {
        let isNew = token.word == clip.newWord
        let text = FuriganaText(token.text, size: 26, color: isNew && tapped ? LBColor.accentText : LBColor.text)
            .padding(.horizontal, 2)
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) {
                if isNew { Capsule().fill(LBColor.accent).frame(height: 4).padding(.horizontal, 2) }
            }
            .shadow(color: .black.opacity(0.5), radius: 8)
        if isNew {
            Button {
                player?.playSnippet(from: token.start - 0.15, to: token.end + 0.2)
                if !tapped { Haptics.bang() }
                withAnimation(LBMotion.arrive) { tapped = true }
            } label: { text }
                .buttonStyle(PressStyle())
                .bangBurst(trigger: tapped ? 1 : 0, pieces: 12, reach: 90)
                .accessibilityLabel(token.plain)
                .accessibilityIdentifier("try-word")
        } else {
            text
        }
    }
}

/// A small version of the word card for the try-it step.
private struct MiniCard: View {
    let word: Word
    let meaningHere: String?

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            FuriganaText(word.lemma, size: 30, color: LBColor.text, rubyColor: LBColor.textMuted)
            VStack(alignment: .leading, spacing: 4) {
                Text(meaningHere ?? word.meanings[0])
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(LBColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(word.romaji), \(word.band.label.lowercased())")
                    .font(.system(size: 13))
                    .foregroundStyle(LBColor.textMuted)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(LBColor.sheet, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(LBColor.hairline))
        .accessibilityIdentifier("try-card")
    }
}
