import SwiftUI

/// The round end: the score, the words that moved up fanned out as cards, one cheeky line, and a
/// countdown hairline before the next round starts by itself. "Next word" starts it now. Without
/// hands-free the countdown stays off and the page waits for the button.
struct RoundEndPage: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: FeedViewModel
    @State private var countdown: CGFloat = 0
    @State private var shown = false

    var body: some View {
        let round = model.round
        let right = round?.right ?? 0
        let total = round?.tests.count ?? 0
        let movedUp = Array((round?.movedUp ?? []).prefix(3))
        ZStack {
            LBColor.ink
            if let clip = round?.counted.last {
                ClipBackdrop(clip: clip)
                    .opacity(0.16)
                    .accessibilityHidden(true)
            }
            VStack(spacing: 0) {
                VStack(spacing: 4) {
                    Text("Round done")
                        .font(.system(size: 15, weight: .semibold))
                        .opacity(0.8)
                    Text("\(right) of \(total) right")
                        .font(.system(size: 52, weight: .heavy))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .accessibilityIdentifier("round-score")
                    Text(subline(movedUp: round?.movedUp.count ?? 0))
                        .font(.system(size: 18, weight: .medium))
                        .opacity(0.8)
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(LBColor.text)
                .padding(.top, 150)
                .padding(.horizontal, 20)

                ZStack {
                    ForEach(Array(movedUp.enumerated()), id: \.offset) { index, change in
                        if let word = app.library.words[change.wordID] {
                            MiniWordCard(word: word, level: change.to, clipID: app.state.words[change.wordID]?.clipID,
                                         hot: true)
                                .frame(width: 108)
                                .rotationEffect(.degrees(fanAngle(index, of: movedUp.count)))
                                .offset(x: fanOffset(index, of: movedUp.count), y: fanLift(index, of: movedUp.count))
                                .zIndex(index == movedUp.count / 2 ? 1 : 0)
                                .scaleEffect(shown || reduceMotion ? 1 : 0.9)
                                .opacity(shown ? 1 : 0)
                                .animation(LBMotion.arrive.delay(Double(index) * 0.08), value: shown)
                        }
                    }
                }
                .padding(.top, 40)

                Spacer(minLength: 0)

                VStack(spacing: 12) {
                    Text(right == total ? "Clean round. That banged." : "Good round. The ones you missed come back.")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(LBColor.accentText)
                        .multilineTextAlignment(.center)
                    if app.handsFree {
                        CountdownLine(progress: countdown, height: 3)
                            .clipShape(Capsule())
                    }
                    Button("Next word") { model.nextRound() }
                        .buttonStyle(PrimaryPillStyle())
                        .accessibilityIdentifier("next-word")
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("round-end")
        .onAppear { shown = true }
        .task {
            guard app.handsFree else { return }
            withAnimation(LBMotion.countdown(StudyRules.countdown)) { countdown = 1 }
            try? await Task.sleep(for: .seconds(StudyRules.countdown))
            guard !Task.isCancelled, model.activePage?.kind == .roundEnd else { return }
            model.nextRound()
        }
    }

    /// "Three of your words moved up a level", spelled out the way a person says it.
    private func subline(movedUp: Int) -> String {
        switch movedUp {
        case 0: return "Your words held their levels"
        case 1: return "One of your words moved up a level"
        default:
            let formatter = NumberFormatter()
            formatter.numberStyle = .spellOut
            let spelled = formatter.string(from: movedUp as NSNumber) ?? "\(movedUp)"
            return "\(spelled.prefix(1).uppercased() + spelled.dropFirst()) of your words moved up a level"
        }
    }

    private func fanAngle(_ index: Int, of count: Int) -> Double {
        count < 2 ? 0 : [-7.0, 0, 7][count == 2 ? index * 2 : index]
    }

    private func fanOffset(_ index: Int, of count: Int) -> CGFloat {
        count < 2 ? 0 : [-96.0, 0, 96][count == 2 ? index * 2 : index] * (count == 2 ? 0.6 : 1)
    }

    private func fanLift(_ index: Int, of count: Int) -> CGFloat {
        count < 2 ? 0 : [16.0, -6, 16][count == 2 ? index * 2 : index]
    }
}
