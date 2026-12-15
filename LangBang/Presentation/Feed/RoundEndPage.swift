import SwiftUI

/// The round end (CARDS.md, "What moves", Round end): the score over a blur of the last clip, and the
/// round's tested cards dealt into a hand, 110ms apart. A card that reached Legendary this round then
/// comes forward over a blur of the hand and changes status in three beats: over onto its back, a
/// charged tremble with a gold line lit on the back, round again as the gold card with a flash and a
/// burst of gold bangs. "Keep going" brings the next one, never two at once. Then a countdown hairline
/// runs before the next round starts by itself; "Next word" starts it now. Without hands-free the
/// countdown stays off and the page waits for the button.
struct RoundEndPage: View {
    @Environment(AppModel.self) private var app
    @Environment(\.cardsStill) private var still
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let model: FeedViewModel
    @State private var countdown: CGFloat = 0
    @State private var dealt = 0
    /// The Legendary showcases still to come, the first on stage.
    @State private var showcases: [LevelChange] = []
    @State private var showcaseStarted = false
    @State private var done = false

    var body: some View {
        let round = model.round
        let right = round?.right ?? 0
        let total = round?.tests.count ?? 0
        ZStack {
            LBColor.ink
            if let clip = round?.counted.last {
                ClipBlurBackdrop(url: app.library.videoURL(for: clip), seconds: (clip.tokens.first?.start ?? 0) + 0.05)
                    .overlay(Color.black.opacity(0.52))
            }
            VStack(spacing: 0) {
                VStack(spacing: 4) {
                    Text("Round done")
                        .font(.system(size: 15, weight: .semibold))
                        .opacity(0.8)
                    Text("\(right) of \(total) right")
                        .font(.system(size: 42, weight: .bold))
                        .accessibilityLabel("\(right) of \(total) right")
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .accessibilityIdentifier("round-score")
                    Text(Self.moved(round?.movedUp.count ?? 0))
                        .font(.system(size: 18, weight: .medium))
                        .opacity(0.8)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("round-moved")
                }
                .foregroundStyle(LBColor.text)
                .padding(.top, 120)
                .padding(.horizontal, 20)

                hand
                    .padding(.top, 56)

                Spacer(minLength: 0)

                VStack(spacing: 12) {
                    if app.handsFree {
                        CountdownLine(progress: countdown)
                            .clipShape(Capsule())
                    }
                    Button("Next word") { model.nextRound() }
                        .buttonStyle(PrimaryPillStyle())
                        .accessibilityIdentifier("next-word")
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
            .clipBlur(!showcases.isEmpty, reduceTransparency: reduceTransparency)

            if let showcase = showcases.first {
                LegendaryShowcase(change: showcase) {
                    withAnimation(LBMotion.backdrop) { _ = showcases.removeFirst() }
                }
                .id(showcase.wordID)
                .transition(.opacity)
            }
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("round-end")
        .task { await play() }
    }

    /// The round's tested cards, fanned 24 degrees across about a point well below them.
    private var hand: some View {
        let cards = handCards
        return ZStack {
            ForEach(Array(cards.enumerated()), id: \.element.id) { index, content in
                let angle = cards.count < 2 ? 0 : -LBCard.fan / 2 + LBCard.fan * Double(index) / Double(cards.count - 1)
                WordCardFace(content: content, size: .small)
                    .shadow(color: LBColor.cardShadow, radius: 10, y: 6)
                    .rotationEffect(.degrees(index < dealt ? angle : 0), anchor: LBCard.fanPivot)
                    .offset(y: index < dealt || still ? 0 : 120)
                    .opacity(index < dealt ? 1 : 0)
            }
        }
        .frame(height: LBCard.Size.small.height + 30)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("round-hand")
    }

    /// One card per tested word, in the order they were tested, at the status the round left it.
    private var handCards: [CardContent] {
        var seen = Set<String>()
        return (model.round?.tests ?? []).compactMap { test in
            guard seen.insert(test.wordID).inserted else { return nil }
            return app.card(for: test.wordID, token: test.clip.tokens[test.tokenIndex])
        }
    }

    /// The hand is dealt, then each Legendary showcase plays, then the countdown runs.
    private func play() async {
        let count = handCards.count
        try? await Task.sleep(for: .seconds(still ? 0 : LBCard.Time.handStart))
        for _ in 0..<count {
            guard !Task.isCancelled else { return }
            withAnimation(still ? .easeOut(duration: 0.2) : LBMotion.cardArrive) { dealt += 1 }
            if !still { CardHaptic.tick.play() }
            try? await Task.sleep(for: .seconds(still ? 0 : LBCard.Time.handGap))
        }
        let legendary = (model.round?.movedUp ?? []).filter(\.reachedLegendary)
        if !legendary.isEmpty {
            let waited = LBCard.Time.handStart + LBCard.Time.handGap * Double(count)
            try? await Task.sleep(for: .seconds(still ? 0.3 : max(0, LBCard.Time.showcaseAt - waited)))
            withAnimation(LBMotion.backdrop) { showcases = legendary }
            while !showcases.isEmpty {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { return }
            }
        }
        guard app.handsFree else { return }
        withAnimation(LBMotion.countdown(StudyRules.countdown)) { countdown = 1 }
        try? await Task.sleep(for: .seconds(StudyRules.countdown))
        guard !Task.isCancelled, model.activePage?.kind == .roundEnd else { return }
        model.nextRound()
    }

    /// "Five cards moved up", spelled out the way a person says it.
    static func moved(_ count: Int) -> String {
        switch count {
        case 0: return "No card moved up"
        case 1: return "One card moved up"
        default:
            let formatter = NumberFormatter()
            formatter.numberStyle = .spellOut
            let spelled = formatter.string(from: count as NSNumber) ?? "\(count)"
            return "\(spelled.prefix(1).uppercased() + spelled.dropFirst()) cards moved up"
        }
    }
}

/// One card going Legendary, on its own over a blur of the hand. It rises face up as the Epic card,
/// goes over onto its back, trembles with a gold line lit on the back and a buzz that climbs, and comes
/// round as the gold card with a flash and a burst of 28 gold bangs. "Keep going" closes it.
private struct LegendaryShowcase: View {
    @Environment(AppModel.self) private var app
    @Environment(\.cardsStill) private var still
    let change: LevelChange
    let onClose: () -> Void

    @State private var status: CardStatus = .epic
    @State private var turns = 0
    @State private var charging: CardStatus?
    @State private var flash = 0
    @State private var burst = 0
    @State private var closable = false

    var body: some View {
        VStack(spacing: 0) {
            if let content {
                StageCard(content: content, arrival: .rise, turns: turns, charging: charging, flash: flash,
                          fresh: status == .legendary)
                    .bangBurst(trigger: burst, pieces: LBCard.legendaryBurst, reach: 260,
                               colours: (LBColor.goldLight, LBColor.gold))
                    // The round end runs under the status bar, so the card stands lower than a new word's.
                    .padding(.top, LBCard.stageTop + 84)
            }
            Spacer(minLength: 0)
            Button("Keep going", action: onClose)
                .buttonStyle(PrimaryPillStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
                .opacity(closable ? 1 : 0)
                .offset(y: closable || still ? 0 : 18)
                .disabled(!closable)
                .accessibilityIdentifier("keep-going")
        }
        .task { await play() }
    }

    /// The card at the status the showcase has reached: Epic until it comes round gold.
    private var content: CardContent? {
        guard var card = app.card(for: change.wordID) else { return nil }
        card.status = status
        return card
    }

    private func play() async {
        if still {
            status = .legendary
            withAnimation(.easeOut(duration: 0.3)) { closable = true }
            return
        }
        // The rise, then the three beats, timed from the moment the card is up.
        await wait(LBCard.Time.showcaseRise)
        turns += 1
        await wait(LBCard.Time.charge)
        charging = .legendary
        CardHaptic.rise.play()
        await wait(LBCard.Time.chargeTurn - LBCard.Time.charge)
        charging = nil
        turns += 1
        await wait(LBCard.Time.turn * 0.48)
        status = .legendary
        await wait(LBCard.Time.flash - LBCard.Time.chargeTurn - LBCard.Time.turn * 0.48)
        flash += 1
        await wait(LBCard.Time.burst - LBCard.Time.flash)
        burst += 1
        await wait(LBCard.Time.keepGoing - LBCard.Time.burst)
        withAnimation(LBMotion.cardArrive) { closable = true }
    }

    private func wait(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(max(0, seconds)))
    }
}

/// The hairline that fills over a countdown, under the round end's button.
private struct CountdownLine: View {
    let progress: CGFloat

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.white.opacity(0.22))
                Rectangle().fill(.white).frame(width: proxy.size.width * progress)
            }
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }
}
