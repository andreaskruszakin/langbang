import SwiftUI

/// A check plays the clip back in the deck. When it ends, the picture makes room for a
/// recall card. Keep the word's drawing hidden until the learner has answered.
struct TestPage: View {
    @Environment(AppModel.self) private var app
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let isActive: Bool
    let deckTarget: CGPoint?
    @Environment(\.cardsStill) private var still
    @State private var pop: RightAnswerPop.Moment?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                if isActive {
                    let asking = model.round?.asking == true
                    VStack(spacing: 0) {
                        if let test = model.test {
                            PlayerClock(player: model.player(for: page)) { time in
                                SubtitleLine(model: model, page: page, clip: test.clip, time: time,
                                             testedWord: test.tokenIndex)
                            }
                            .padding(.horizontal, 12)
                            .padding(.bottom, 20)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                            .background(alignment: .top) {
                                if let player = model.player(for: page) {
                                    PlayerLayerView(player: player.player, fill: !test.clip.isLandscape)
                                        .id(test.id)
                                        .frame(height: asking && !test.clip.isLandscape
                                               ? (proxy.size.height - LBFeed.deckTop - 8) * 0.82 : nil)
                                        .accessibilityHidden(true)
                                }
                            }
                            .clipped()
                        } else {
                            Spacer()
                        }
                        if asking, let test = model.test {
                            TestSheet(model: model, test: test, availableHeight: proxy.size.height - LBFeed.deckTop - 8)
                                .onAppear { CardHapticTrace.shared.mark("checkShown") }
                                .id(test.id)
                                .transition(still ? .opacity : .asymmetric(
                                    insertion: .modifier(active: RecallTurn(progress: 0), identity: RecallTurn(progress: 1))
                                        .animation(.easeInOut(duration: 0.36)),
                                    removal: .opacity.animation(LBMotion.press)))
                        } else {
                            closedCard
                                .transition(.opacity.animation(LBMotion.press))
                        }
                    }
                    .background(LBColor.cardDark)
                    .clipShape(RoundedRectangle(cornerRadius: LBFeed.corner, style: .continuous))
                    .padding(.horizontal, LBFeed.inset)
                    .padding(.top, LBFeed.deckTop)
                    .padding(.bottom, 8)
                }
                if let pop {
                    RightAnswerPop(moment: pop, page: proxy.size, deckTarget: deckTarget) {
                        if self.pop?.id == pop.id { self.pop = nil }
                    }
                        .id(pop.id)
                }
            }
            .animation(still ? nil : LBMotion.tintFill, value: model.round?.asking)
        }
        .onChange(of: model.round?.picked) { _, picked in
            guard picked != nil else { pop = nil; return }
            guard let test = model.test, let change = model.round?.change,
                  let content = app.card(for: test.wordID, token: test.clip.tokens[test.tokenIndex]) else { return }
            let returning = model.round?.reviewWords.contains(test.wordID) == true
            pop = RightAnswerPop.Moment(content: content, change: change, right: picked == test.answer,
                                        returning: returning, recovered: app.missed.contains(test.wordID))
        }
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("test-page")
    }

    /// Hold the word face down while the learner listens. A drawing could give it away.
    private var closedCard: some View {
        HStack(spacing: 12) {
            if let word = model.test?.wordID ?? model.handWord {
                WordStamp(wordID: word)
            }
            if let round = model.round, !round.tests.isEmpty {
                Text("Check \(round.testIndex + 1) of \(round.tests.count)")
                    .font(.system(size: 16, weight: .medium))
                    .monospacedDigit()
                    .accessibilityIdentifier("recall-back")
                    .onAppear { CardHapticTrace.shared.mark("recallBack") }
            }
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .frame(height: LBFeed.handHeight + 12)
        .background(LBColor.cardDark)
    }
}

/// Grow from the stamp at the lower left. Swap sides edge-on so the answers never mirror.
private struct RecallTurn: AnimatableModifier {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let back = progress < 0.5
        content
            .opacity(back ? 0 : 1)
            .overlay {
                if back {
                    RoundedRectangle(cornerRadius: LBFeed.corner, style: .continuous)
                        .fill(LBColor.inkRaised)
                        .overlay { BangMark(height: 96, color: .white).bangLight(height: 96) }
                }
            }
            .rotation3DEffect(.degrees(Double(back ? progress : progress - 1) * 180),
                              axis: (x: 0, y: 1, z: 0), perspective: LBCard.perspective)
            .scaleEffect(x: 0.09 + 0.91 * progress, y: 0.17 + 0.83 * progress, anchor: .bottomLeading)
            .offset(x: 20 * (1 - progress), y: -15 * (1 - progress))
            .allowsHitTesting(progress > 0.9)
    }
}

/// The dark sheet of one test: its number, a button that plays the clip again, the question and
/// four answers.
private struct TestSheet: View {
    let model: FeedViewModel
    let test: TestQuestion
    let availableHeight: CGFloat
    @State private var presses = 0

    private var round: FeedViewModel.Round? { model.round }
    private var picked: Int? { round?.picked }
    private var token: Token { test.clip.tokens[test.tokenIndex] }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Check \((round?.testIndex ?? 0) + 1) of \(round?.tests.count ?? 0)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.72))
                    Text("What does \(Text(token.plain).font(LBFont.japanese(22, weight: .bold))) mean?")
                        .font(.system(size: 22, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("test-question")
                }
                Spacer(minLength: 4)
                Button {
                    presses += 1
                    model.replayTest()
                } label: {
                    LBIcon.replay.image(20)
                        .iconPress(.replay, trigger: presses)
                        .frame(width: 44, height: 44)
                        .studyControl(Circle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Play again")
                .accessibilityIdentifier("test-replay")
            }
            .padding(.horizontal, 6)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(Array(test.choices.enumerated()), id: \.offset) { index, choice in
                    AnswerButton(text: choice, state: state(of: index)) { model.answer(index) }
                        .disabled(picked != nil)
                        .accessibilityIdentifier(LaunchOptions.current.markRight && index == test.answer
                                                 ? "answer-\(index)-right" : "answer-\(index)")
                }
            }
        }
        .padding(12)
        .padding(.top, 6)
        .frame(minHeight: min(330, availableHeight * 0.46))
        .foregroundStyle(.white)
        .background(LBColor.cardDark)
        .overlay(alignment: .top) {
            // The five cuts along the fold track where the learner is in this round.
            HStack(spacing: 5) {
                ForEach(0..<(round?.tests.count ?? 0), id: \.self) { index in
                    Capsule().fill(.white.opacity(index <= (round?.testIndex ?? 0) ? 1 : 0.24))
                }
            }
            .frame(height: 3)
            .padding(.horizontal, 22)
            .offset(y: 5)
            .accessibilityHidden(true)
        }
        .overlay(alignment: .top) {
            HStack {
                Circle().frame(width: 20).offset(x: -10)
                Spacer()
                Circle().frame(width: 20).offset(x: 10)
            }
            .foregroundStyle(LBColor.ink)
            .frame(height: 20)
            .offset(y: -10)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .animation(LBMotion.arrive, value: picked)
        .onChange(of: picked) { _, new in
            if let new, new == test.answer { CardHaptic.yes.play() }
        }
        .sensoryFeedback(trigger: picked) { _, new in
            guard let new, new != test.answer else { return nil }
            return .error
        }
    }

    private func state(of index: Int) -> AnswerButton.State {
        guard let picked else { return .open }
        if index == test.answer { return .right }
        return index == picked ? .wrong : .faded
    }
}

/// Four equal choices. Once the learner picks, a checkmark and cross make the result
/// readable without colour.
private struct AnswerButton: View {
    enum State { case open, right, wrong, faded }

    let text: String
    let state: State
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        Button(action: action) {
            HStack(spacing: 6) {
                if state == .right || state == .wrong {
                    Image(systemName: state == .right ? "checkmark" : "xmark")
                        .font(.system(size: 13, weight: .bold))
                }
                Text(text)
                    .font(.system(size: 16, weight: state == .right ? .semibold : .medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 72)
            .studyControl(shape, selected: state == .right)
            .opacity(state == .faded ? 0.4 : state == .wrong ? 0.6 : 1)
        }
        .buttonStyle(PressStyle())
        .accessibilityValue(state == .right ? "Right" : state == .wrong ? "Wrong" : "")
    }
}

/// A test answered: the word's small card pops up over the sheet. Right, it turns over into its next
/// status, a pill names it ("美味しい is Rare now", "Right once"), and the card flies into the mini
/// deck. Wrong, the pill reads "Needs a refresh" and the card drops
/// back.
struct RightAnswerPop: View {
    struct Moment: Identifiable {
        let id = UUID()
        let content: CardContent
        let change: LevelChange
        let right: Bool
        let returning: Bool
        let recovered: Bool
    }

    @Environment(\.cardsStill) private var still
    let moment: Moment
    let page: CGSize
    let deckTarget: CGPoint?
    let onDone: () -> Void

    @State private var shown = false
    @State private var status: CardStatus = .common
    @State private var angle: Double = 0
    @State private var fresh = false
    @State private var gone = false

    /// Where the pill and the card stand together, over the top of the sheet.
    private var rest: CGPoint { CGPoint(x: page.width / 2, y: page.height * 0.34) }
    /// The status pill and gap put the centre of the card 24 points below the stack's centre.
    private var exitOffset: CGSize {
        guard !still, gone else { return .zero }
        guard moment.right else { return CGSize(width: 0, height: 60) }
        guard let deckTarget else { return .zero }
        return CGSize(width: deckTarget.x - rest.x, height: deckTarget.y - rest.y - 24)
    }

    var body: some View {
        let content = { var card = moment.content; card.status = status; card.needsRefresh = false; return card }()
        VStack(spacing: 14) {
            pillView
                .opacity(shown && !gone ? 1 : 0)
            WordCardFace(content: content, size: .small, fresh: fresh)
                .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: LBCard.perspective)
                .shadow(color: LBColor.cardShadow, radius: 14, y: 10)
                .scaleEffect(still ? 1 : gone ? 0.2 : (shown ? 1 : 0.7))
                .offset(still || shown ? exitOffset : CGSize(width: 0, height: 36))
                .opacity(shown ? 1 : 0)
                .animation(moment.right && !still
                           ? .easeIn(duration: LBCard.Time.popLeave * 0.35).delay(LBCard.Time.popLeave * 0.65)
                           : .easeIn(duration: LBCard.Time.popLeave)) { card in
                    card.opacity(gone ? 0 : 1)
                }
        }
        .position(x: rest.x, y: rest.y)
        .allowsHitTesting(false)
        .task { await play() }
    }

    private var pillView: some View {
        let word = moment.content.written
        let title: String
        if !moment.right {
            title = CardStatus.needsRefresh
        } else if moment.recovered {
            title = "You got \(word) this time"
        } else if moment.returning {
            title = "You remembered \(word)"
        } else {
            title = moment.change.statusUp ? "\(word) is \(moment.change.toStatus.title) now" : "\(word) is \(moment.change.toStatus.title)"
        }
        return HStack(spacing: 6) {
            if moment.right {
                LBIcon(status: moment.change.toStatus).image(14)
            }
            Text(title)
                .font(.system(size: 14, weight: .semibold))
            if moment.right && !moment.returning && !moment.recovered {
                Text(moment.change.toStatus.earned)
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 14)
        .frame(height: 34)
        .studyControl(Capsule())
        .padding(.horizontal, 32)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("status-pill")
    }

    private func play() async {
        let clock = ContinuousClock()
        let start = clock.now
        let change = moment.change
        let turns = !still && moment.right && change.statusUp
        status = turns ? change.fromStatus : change.toStatus
        withAnimation(still ? LBMotion.press : LBMotion.arrive) { shown = true }
        do {
            if turns {
                let half = LBCard.Time.popTurn / 2
                try await clock.sleep(until: start + .seconds(LBCard.Time.popTurnAt))
                withAnimation(.easeIn(duration: half)) { angle = 90 }
                try await clock.sleep(for: .seconds(half))
                status = change.toStatus
                angle = -90
                withAnimation(.easeOut(duration: half)) { angle = 0 }
                CardHaptic.thud.play()
                fresh = true
            }
            try await clock.sleep(until: start + .seconds(LBCard.Time.popLeaveAt))
            withAnimation(.easeIn(duration: LBCard.Time.popLeave)) { gone = true }
            try await clock.sleep(for: .seconds(LBCard.Time.popLeave))
            onDone()
        } catch { return }
    }
}
