import SwiftUI

/// The new-word moment over the opening clip (CARDS.md, "What moves", New word). The clip's paused
/// frame blurs behind; the word's card is dealt in face down, lands and turns over. Face up, it
/// speaks: the word as it was said in the clip, then its meaning. Then the five second countdown runs
/// along its top. At zero, or on "Play the clip", the card settles in the hand under the video.
/// The counter counts it as it lands. A finger on the card holds the countdown; a tap
/// turns it over; the hear button says both again and starts the countdown over.
struct NewWordCard: View {
    @Environment(AppModel.self) private var app
    @Environment(\.cardsStill) private var still
    let model: FeedViewModel
    let wordID: String
    let clip: Clip
    let destination: CGRect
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
                              takeTo: hand(in: proxy), onFaceUp: arrived)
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

    private func hand(in proxy: GeometryProxy) -> CGSize {
        let frame = proxy.frame(in: .named(DotFlights.space))
        guard !destination.isEmpty, wordID == model.handWord else { return .zero }
        return CGSize(width: destination.midX - frame.midX,
                      height: destination.midY - frame.minY - LBCard.newWordTop - LBCard.Size.large.height / 2)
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

    private func take() {
        guard !taken else { return }
        WordVoice.shared.stop()
        CardHaptic.tick.play()
        taken = true
        let page = model.activeID
        Task {
            try? await Task.sleep(for: .seconds(still ? 0.1 : LBCard.Time.take))
            guard model.activeID == page, model.card == wordID else { return }
            app.see(wordID)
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
