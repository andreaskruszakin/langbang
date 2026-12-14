import SwiftUI

/// The five tests at the end of a round, one after another on one page. Each plays a clip that
/// counted once, with its sentence and the tested word lit, and only when the clip ends does the
/// paper sheet come up to ask what that word means. The clip rests on its last frame while the
/// learner chooses; the sheet's replay button plays it again. After a pick the right answer tints green and a wrong pick red, and the word's small card
/// pops out over the sheet (CARDS.md, "What moves", Right answer); 1.5 seconds later the next test
/// comes while the card finishes its moment.
struct TestPage: View {
    @Environment(AppModel.self) private var app
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let isActive: Bool
    @Environment(\.cardsStill) private var still
    @State private var pop: RightAnswerPop.Moment?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                LBColor.ink
                if let test = model.test, isActive {
                    if let player = model.player(for: page) {
                        PlayerLayerView(player: player.player)
                            .frame(width: proxy.size.width, height: proxy.size.height * 0.56)
                            .clipped()
                            .opacity(model.round?.asking == true ? 0.7 : 1)
                            .id(test.id)
                            .accessibilityHidden(true)
                    }
                    SubtitleLine(model: model, page: page, clip: test.clip, time: 0, focus: test.tokenIndex)
                        .padding(.horizontal, 18)
                        .padding(.top, 196)
                    if model.round?.asking == true {
                        TestSheet(model: model, test: test)
                            .frame(height: proxy.size.height * 0.52)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                            .id(test.id)
                            .transition(still ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    }
                }
                if let pop {
                    RightAnswerPop(moment: pop, page: proxy.size) { if self.pop?.id == pop.id { self.pop = nil } }
                        .id(pop.id)
                }
            }
            .animation(LBMotion.arrive, value: model.test?.id)
            .animation(LBMotion.arrive, value: model.round?.asking)
        }
        .onChange(of: model.round?.picked) { _, picked in
            guard picked != nil, let test = model.test, let change = model.round?.change,
                  let content = app.card(for: test.wordID, token: test.clip.tokens[test.tokenIndex]) else { return }
            pop = RightAnswerPop.Moment(content: content, change: change, right: picked == test.answer)
        }
        .ignoresSafeArea()
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("test-page")
    }
}

/// The dark sheet of one test: its number, a button that plays the clip again, the question and
/// four answers.
private struct TestSheet: View {
    @Environment(AppModel.self) private var app
    let model: FeedViewModel
    let test: TestQuestion
    @State private var presses = 0

    private var round: FeedViewModel.Round? { model.round }
    private var picked: Int? { round?.picked }
    private var token: Token { test.clip.tokens[test.tokenIndex] }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("Check \((round?.testIndex ?? 0) + 1) of \(round?.tests.count ?? 0)")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
                Spacer(minLength: 8)
                Button {
                    presses += 1
                    model.replayTest()
                } label: {
                    HStack(spacing: 5) {
                        LBIcon.replay.image(15)
                            .iconPress(.replay, trigger: presses)
                        Text("Play again")
                            .font(.system(size: 13, weight: .medium))
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .spillGlass(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("test-replay")
            }
            Text("What does \(Text(token.plain).font(LBFont.japanese(22, weight: .heavy))) mean?")
                .font(.expanded(20))
                .textCase(.uppercase)
                .lineSpacing(2)
                .accessibilityIdentifier("test-question")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(Array(test.choices.enumerated()), id: \.offset) { index, choice in
                    AnswerButton(text: choice, state: state(of: index)) { model.answer(index) }
                        .disabled(picked != nil)
                        .accessibilityIdentifier(LaunchOptions.current.markRight && index == test.answer
                                                 ? "answer-\(index)-right" : "answer-\(index)")
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LBColor.cardDark, in: UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous))
        .overlay {
            UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous)
                .strokeBorder(.white.opacity(0.12), lineWidth: 0.5)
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

/// One of the four answers, on the feed's glass, 72pt tall so a forty-character meaning wraps to two
/// lines. Picked, the right answer's edges widen and it gets a tick; a wrong pick gets a cross and
/// steps back with the rest. No fill turns red or green.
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
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .spillSplit(state == .right ? 0.75 : 0)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(height: 72)
            .spillGlass(shape, on: state == .right)
            .opacity(state == .faded ? 0.4 : state == .wrong ? 0.6 : 1)
        }
        .buttonStyle(PressStyle())
        .accessibilityValue(state == .right ? "Right" : state == .wrong ? "Wrong" : "")
    }
}

/// A test answered: the word's small card pops up over the sheet. Right, it turns over into its next
/// status, a pill names it ("美味しい is Rare now", "Right once"), and the card flies into the level
/// pill, where "+20 EXP" shows as it lands. Wrong, the pill reads "Needs a refresh" and the card drops
/// back. The timings are the mock's.
struct RightAnswerPop: View {
    struct Moment: Identifiable {
        let id = UUID()
        let content: CardContent
        let change: LevelChange
        let right: Bool
    }

    @Environment(AppModel.self) private var app
    @Environment(\.cardsStill) private var still
    let moment: Moment
    let page: CGSize
    let onDone: () -> Void

    @State private var shown = false
    @State private var status: CardStatus = .common
    @State private var angle: Double = 0
    @State private var fresh = false
    @State private var pill = false
    @State private var gone = false
    @State private var burst = 0

    /// Where the pill and the card stand together, over the top of the sheet.
    private var rest: CGPoint { CGPoint(x: page.width / 2, y: page.height * 0.34) }
    /// The level pill's centre in the top bar: at the right, under the status bar.
    private var levelPill: CGSize {
        CGSize(width: page.width - DSSpacing.screenPadding - 48 - rest.x, height: 82 - rest.y - 24)
    }

    var body: some View {
        let content = { var card = moment.content; card.status = status; card.needsRefresh = false; return card }()
        VStack(spacing: 14) {
            pillView
                .opacity(pill && !gone ? 1 : 0)
                .offset(y: pill || still ? 0 : 8)
            WordCardFace(content: content, size: .small, fresh: fresh)
                .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: LBCard.perspective)
                .shadow(color: LBColor.cardShadow, radius: 14, y: 10)
                .bangBurst(trigger: burst, pieces: LBCard.rightBurst, reach: 90)
                .scaleEffect(gone ? 0.2 : (shown ? 1 : 0.4))
                .offset(gone && moment.right ? levelPill : CGSize(width: 0, height: gone ? 60 : (shown || still ? 0 : 90)))
                .opacity(gone ? 0 : (shown ? 1 : 0))
        }
        .position(x: rest.x, y: rest.y)
        .allowsHitTesting(false)
        .task { await play() }
    }

    private var pillView: some View {
        let word = moment.content.written
        let title = !moment.right ? CardStatus.needsRefresh
            : moment.change.statusUp ? "\(word) is \(moment.change.toStatus.title) now" : "\(word) is \(moment.change.toStatus.title)"
        return HStack(spacing: 6) {
            if moment.right {
                LBIcon(status: moment.change.toStatus).image(14)
            }
            Text(title)
                .font(.system(size: 14, weight: .semibold))
            if moment.right {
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
        .spillGlass(Capsule())
        .padding(.horizontal, 32)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("status-pill")
    }

    private func play() async {
        let change = moment.change
        status = change.fromStatus
        let time = still ? { (_: Double) in 0.15 } : { (seconds: Double) in seconds }
        withAnimation(still ? LBMotion.leave : LBMotion.cardArrive) { shown = true }
        if moment.right && change.statusUp {
            await wait(time(LBCard.Time.popTurnAt))
            if still {
                status = change.toStatus
            } else {
                withAnimation(.easeIn(duration: LBCard.Time.popTurn / 2)) { angle = 90 }
                await wait(LBCard.Time.popTurn / 2)
                status = change.toStatus
                angle = -90
                withAnimation(.easeOut(duration: LBCard.Time.popTurn / 2)) { angle = 0 }
                CardHaptic.thud.play()
                burst += 1
            }
            fresh = true
            await wait(time(max(0, LBCard.Time.pillAt - LBCard.Time.popTurnAt - (still ? 0 : LBCard.Time.popTurn / 2))))
        } else {
            status = change.toStatus
            await wait(time(LBCard.Time.pillAt))
        }
        withAnimation(LBMotion.arrive) { pill = true }
        await wait(time(LBCard.Time.popLeaveAt - LBCard.Time.pillAt))
        withAnimation(still ? LBMotion.leave : LBMotion.cardTake) { gone = true }
        if moment.right {
            await wait(time(LBCard.Time.popLeave) * 0.86)
            app.expGain = AppModel.ExpGain(amount: Exp.rightAnswer)
        }
        await wait(time(LBCard.Time.popLeave) * 0.3)
        onDone()
    }

    private func wait(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }
}
