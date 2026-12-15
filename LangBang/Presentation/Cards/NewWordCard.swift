import SwiftUI

/// The new-word moment over the opening clip (CARDS.md, "What moves", New word). The clip's paused
/// frame blurs behind; the word's card is dealt in face down, lands and turns over. Face up, it
/// speaks: the word as it was said in the clip, then its meaning. Then the five second countdown runs
/// along its top. At zero, or on "Play the clip", the card flies into the words counter, the counter
/// counts it, the blur clears and the clip plays. A finger on the card holds the countdown; a tap
/// turns it over; the hear button says both again and starts the countdown over.
struct NewWordCard: View {
    @Environment(AppModel.self) private var app
    @Environment(\.cardsStill) private var still
    let model: FeedViewModel
    let wordID: String
    let clip: Clip
    @State private var countdown: CGFloat = 0
    @State private var faceUp = false
    @State private var taken = false
    @State private var buttonShown = false
    /// Bumped by the hear button, so the countdown starts over.
    @State private var round = 0
    /// A finger is on the card: the countdown holds.
    @State private var held = false

    private var token: Token? { clip.tokenIndex(of: wordID).map { clip.tokens[$0] } }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                ClipBlurBackdrop(url: app.library.videoURL(for: clip), seconds: (token?.start ?? 0) + 0.05)
                    .overlay(Color.black.opacity(0.34))
                    .opacity(taken ? 0 : 1)
                    .animation(LBMotion.backdrop, value: taken)
                if let content = app.card(for: wordID, token: token) {
                    StageCard(content: content, countdown: faceUp ? countdown : nil, onHear: hear, taken: taken,
                              takeTo: counter(in: proxy.size), onFaceUp: arrived)
                        .simultaneousGesture(DragGesture(minimumDistance: 0)
                            .onChanged { _ in held = true }
                            .onEnded { _ in held = false })
                        .padding(.top, LBCard.newWordTop)
                    Button("Play the clip", action: take)
                        .buttonStyle(PrimaryPillStyle())
                        .padding(.horizontal, 24)
                        .padding(.bottom, 8)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .opacity(buttonShown && !taken ? 1 : 0)
                        .offset(y: buttonShown || still ? 0 : 18)
                        .disabled(taken)
                        .accessibilityIdentifier("play-clip")
                }
            }
        }
        .onAppear {
            let delay = still ? 0 : LBCard.Time.flight + 0.4
            withAnimation(LBMotion.cardArrive.delay(delay)) { buttonShown = true }
        }
        .task(id: round) { await runCountdown() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("new-word-card")
    }

    /// The words counter's centre, from the card's resting centre: "128 words seen" at the end of the
    /// top bar's row.
    private func counter(in size: CGSize) -> CGSize {
        CGSize(width: size.width / 2 - 22 - 45,
               height: LBLayout.feedTopBar / 2 - LBCard.newWordTop - LBCard.Size.large.height / 2)
    }

    private func arrived() {
        faceUp = true
        model.sayCard(wordID, in: clip)
        round += 1
    }

    private func hear() {
        model.sayCard(wordID, in: clip)
        round += 1
    }

    /// The card flies into the words counter, which counts it as it lands; the clip plays as the
    /// blur clears.
    private func take() {
        guard !taken else { return }
        WordVoice.shared.stop()
        CardHaptic.tick.play()
        taken = true
        Task {
            try? await Task.sleep(for: .seconds(still ? 0.1 : LBCard.Time.take * 0.86))
            app.see(wordID)
            try? await Task.sleep(for: .seconds(still ? 0.1 : LBCard.Time.take * 0.14))
            model.nextCard()
        }
    }

    /// Fills the hairline over the countdown in tenths of a second, once the card is face up,
    /// standing still while the card is held. At zero the card is taken.
    private func runCountdown() async {
        guard faceUp else { return }
        let tick = 0.1
        var elapsed = 0.0
        countdown = 0
        while elapsed < StudyRules.countdown {
            try? await Task.sleep(for: .seconds(tick))
            guard !Task.isCancelled else { return }
            if held { continue }
            elapsed += tick
            withAnimation(LBMotion.countdown(tick)) { countdown = min(1, elapsed / StudyRules.countdown) }
        }
        take()
    }
}

/// The white button under a card that has the stage, 58pt tall: "Play the bang", "Next word",
/// "Keep going". `dark` is the ink one, for paper.
struct CardButtonStyle: ButtonStyle {
    var dark = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(dark ? LBColor.paper : LBColor.paperInk)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(dark ? LBColor.paperInk : Color.white, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(LBMotion.press, value: configuration.isPressed)
    }
}
