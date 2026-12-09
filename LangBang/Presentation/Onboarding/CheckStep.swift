import SwiftUI

/// Check, the placement test (PLAN.md): up to six words from `study.json`, commonest first, each
/// "What does X mean?" with four answers. It stops at the first miss. The result is the band of the
/// last word answered right, or 0 when the first is wrong, and every word at or below that band
/// starts at the top level. `onDone` gets the band; skipping is the dock's own button.
///
/// A right answer turns green, pops and throws nine small bangs, and Bang hops; a wrong one shakes
/// and goes gray while the right one turns green, and Bang shakes his head. Either way the next
/// word (or the end) comes 1.5 seconds later. Leaving the screen cancels the wait.
struct CheckStep: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let flow: OnboardingFlow
    let onDone: (Int) -> Void
    @State private var questions: [Question] = []
    @State private var index = 0
    @State private var picked: Int?
    /// The band of the last word answered right.
    @State private var passed = 0
    /// Each answer's centre, where its burst starts.
    @State private var centres: [Int: CGPoint] = [:]
    @State private var pops = 0
    @State private var shakes = 0

    struct Question: Identifiable {
        let word: Word
        let choices: [String]
        let answer: Int
        var id: String { word.id }
    }

    var body: some View {
        QuestionPage(title: OnboardingCopy.Check.title) {
            ZStack(alignment: .topLeading) {
                if index < questions.count {
                    sheet(questions[index])
                        .id(questions[index].id)
                        .transition(.asymmetric(insertion: reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity),
                                                removal: .opacity.animation(LBMotion.screenLeave)))
                }
            }
        }
        .animation(LBMotion.onboard, value: index)
        .onAppear { if questions.isEmpty { questions = makeQuestions() } }
        .task(id: picked) { await moveOn() }
        .accessibilityIdentifier("placement")
    }

    private func sheet(_ question: Question) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(OnboardingCopy.Check.counter(index + 1, of: questions.count))
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(LBColor.paperMuted)
                .padding(.bottom, 8)
            Text("\(OnboardingCopy.Check.question.0)\(Text(question.word.written).font(LBFont.japanese(26, weight: .bold)))\(OnboardingCopy.Check.question.1)")
                .font(.system(size: 26, weight: .bold))
                .tracking(-0.26)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("placement-question")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: LBOnboard.optionGap),
                                GridItem(.flexible(), spacing: LBOnboard.optionGap)],
                      spacing: LBOnboard.optionGap) {
                ForEach(Array(question.choices.enumerated()), id: \.offset) { choice, meaning in
                    answerButton(choice, meaning, in: question)
                        .onboardingRise(choice + 1)
                }
            }
            .padding(.top, 18)
        }
        .onboardingRise(0)
        .foregroundStyle(LBColor.paperInk)
        .animation(.easeOut(duration: 0.2), value: picked)
    }

    private func answerButton(_ choice: Int, _ meaning: String, in question: Question) -> some View {
        let state = state(choice, question)
        return Button { pick(choice, in: question) } label: {
            Text(meaning)
                .font(.system(size: 16, weight: state == .right ? .semibold : .medium))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .foregroundStyle(state == .wrong ? LBColor.paperMuted : LBColor.paperInk)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: LBOnboard.answer)
                .background(state.fill, in: RoundedRectangle(cornerRadius: LBOnboard.optionCorner, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: LBOnboard.optionCorner, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .disabled(picked != nil)
        .modifier(Punch(trigger: choice == picked && state == .right ? pops : 0))
        .modifier(Shake(trigger: choice == picked && state == .wrong ? shakes : 0))
        .onGeometryChange(for: CGPoint.self) { proxy in
            let frame = proxy.frame(in: .named(OnboardingSpace.name))
            return CGPoint(x: frame.midX, y: frame.midY)
        } action: { centres[choice] = $0 }
        .accessibilityIdentifier("placement-answer-\(choice)")
    }

    private enum AnswerState {
        case open, right, wrong
        var fill: Color {
            switch self {
            case .open: LBColor.paperCard
            case .right: LBColor.rightOnPaper
            case .wrong: LBColor.paperFill
            }
        }
    }

    private func state(_ choice: Int, _ question: Question) -> AnswerState {
        guard let picked else { return .open }
        if choice == question.answer { return .right }
        return choice == picked ? .wrong : .open
    }

    private func pick(_ choice: Int, in question: Question) {
        picked = choice
        if choice == question.answer {
            passed = question.word.band.rawValue
            pops += 1
            OnboardHaptic.yes.play()
            flow.act(.hop)
            flow.say(OnboardingCopy.Check.right)
            if let centre = centres[choice] { flow.burst(at: centre, pieces: 9) }
        } else {
            shakes += 1
            OnboardHaptic.nope.play()
            flow.act(.no)
            flow.say(OnboardingCopy.Check.wrong)
        }
    }

    /// Runs whenever an answer is picked; cancelled if the learner leaves first.
    private func moveOn() async {
        guard let picked, index < questions.count else { return }
        try? await Task.sleep(for: .milliseconds(1500))
        guard !Task.isCancelled else { return }
        if picked == questions[index].answer, index + 1 < questions.count {
            self.picked = nil
            index += 1
        } else {
            onDone(passed)
        }
    }

    private func makeQuestions() -> [Question] {
        var generator = SeededGenerator(seed: app.options.seed ?? UInt64(Date.now.timeIntervalSince1970))
        let planner = RoundPlanner(clips: app.library.clips, words: app.library.words, levels: { _ in nil })
        return app.library.study.placement.questions.compactMap { id -> Question? in
            guard let word = app.library.words[id] else { return nil }
            let choices = ([word.shortMeaning] + planner.distractors(for: word, using: &generator))
                .shuffled(using: &generator)
            guard let answer = choices.firstIndex(of: word.shortMeaning) else { return nil }
            return Question(word: word, choices: choices, answer: answer)
        }
    }
}
