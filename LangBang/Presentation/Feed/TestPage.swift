import SwiftUI

/// The five tests at the end of a round, one after another on one page. Each replays a clip that
/// counted, holds its sentence with the tested word lit, and asks on a paper sheet what that word
/// means. After a pick the right answer tints green, a wrong pick red, and a result row shows the
/// word's new level; 1.5 seconds later the next test comes.
struct TestPage: View {
    @Environment(AppModel.self) private var app
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let isActive: Bool

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                LBColor.ink
                if let test = model.test, isActive {
                    if let player = model.player(for: page) {
                        PlayerLayerView(player: player.player)
                            .frame(width: proxy.size.width, height: proxy.size.height * 0.56)
                            .clipped()
                            .opacity(0.7)
                            .id(test.id)
                            .accessibilityHidden(true)
                    }
                    SubtitleLine(model: model, page: page, clip: test.clip, time: 0, focus: test.tokenIndex)
                        .padding(.horizontal, 18)
                        .padding(.top, 196)
                    TestSheet(model: model, test: test)
                        .frame(height: proxy.size.height * 0.52)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .id(test.id)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(LBMotion.arrive, value: model.test?.id)
        }
        .ignoresSafeArea()
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("test-page")
    }
}

/// The paper sheet of one test: its number, the question, four answers and, once answered, the
/// result row and the cheeky line.
private struct TestSheet: View {
    @Environment(AppModel.self) private var app
    let model: FeedViewModel
    let test: TestQuestion

    private var round: FeedViewModel.Round? { model.round }
    private var picked: Int? { round?.picked }
    private var token: Token { test.clip.tokens[test.tokenIndex] }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("Check \((round?.testIndex ?? 0) + 1) of \(round?.tests.count ?? 0)")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(LBColor.paperMuted)
            Text("What does \(Text(token.plain).font(LBFont.japanese(22, weight: .bold))) mean?")
                .font(.system(size: 22, weight: .semibold))
                .lineSpacing(2)
                .accessibilityIdentifier("test-question")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(Array(test.choices.enumerated()), id: \.offset) { index, choice in
                    AnswerButton(text: choice, state: state(of: index)) { model.answer(index) }
                        .disabled(picked != nil)
                        .accessibilityIdentifier("answer-\(index)")
                }
            }
            if let picked, let change = round?.change {
                ResultRow(test: test, change: change, right: picked == test.answer)
                    .transition(.opacity.combined(with: .offset(y: 8)))
                Text(picked == test.answer ? "Nice, repetition is the key to banging." : "Not that one. It'll be back.")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(LBColor.accentOnPaper)
                    .transition(.opacity)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(LBColor.paperInk)
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LBColor.paper, in: UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous))
        .animation(LBMotion.arrive, value: picked)
        .sensoryFeedback(trigger: picked) { _, new in
            guard let new else { return nil }
            return new == test.answer ? .success : .error
        }
    }

    private func state(of index: Int) -> AnswerButton.State {
        guard let picked else { return .open }
        if index == test.answer { return .right }
        return index == picked ? .wrong : .faded
    }
}

/// One of the four answers. 72pt tall so a forty-character meaning wraps to two lines.
private struct AnswerButton: View {
    enum State { case open, right, wrong, faded }

    let text: String
    let state: State
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 16, weight: state == .open || state == .faded ? .medium : .semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .foregroundStyle(state == .right || state == .wrong ? Color.white : LBColor.paperInk)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .frame(height: 72)
                .background(fill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .opacity(state == .faded ? 0.5 : 1)
        }
        .buttonStyle(PressStyle())
        .accessibilityValue(state == .right ? "Right" : state == .wrong ? "Wrong" : "")
    }

    private var fill: Color {
        switch state {
        case .open, .faded: LBColor.paperFill
        case .right: LBColor.right
        case .wrong: LBColor.accent
        }
    }
}

/// The word just tested: its clip frame, the word, its pips and level, and "+20 EXP" when right.
/// A move up pops the pips once.
private struct ResultRow: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let test: TestQuestion
    let change: LevelChange
    let right: Bool
    @State private var popped = false

    var body: some View {
        let token = test.clip.tokens[test.tokenIndex]
        HStack(spacing: 10) {
            ClipFrame(url: app.library.videoURL(for: test.clip), seconds: token.start + 0.05)
                .frame(width: 46, height: 46)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(app.library.words[test.wordID]?.written ?? token.plain)
                    .font(LBFont.japanese(16, weight: .bold))
                    .lineLimit(1)
                HStack(spacing: 7) {
                    Pips(level: change.to, hot: change.movedUp)
                        .scaleEffect(popped && !reduceMotion ? 1.15 : 1, anchor: .leading)
                    Text(change.movedUp ? "Now level \(change.to)" : "Still level \(change.to)")
                        .contentTransition(.numericText())
                }
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(LBColor.paperMuted)
            }
            Spacer(minLength: 8)
            if right {
                Text("+\(Exp.rightAnswer) EXP")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(LBColor.accentOnPaper)
            }
        }
        .padding(.leading, 7)
        .padding(.trailing, 12)
        .padding(.vertical, 7)
        .background(Color.black.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("test-result")
        .task {
            guard change.movedUp else { return }
            withAnimation(LBMotion.pop) { popped = true }
            try? await Task.sleep(for: .milliseconds(260))
            withAnimation(LBMotion.arrive) { popped = false }
        }
    }
}
