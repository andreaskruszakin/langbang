import SwiftUI

/// Check, the placement test (PLAN.md): up to six words from `study.json`, commonest first, each
/// "What does X mean?" with four answers. It stops at the first miss. The result is the band of the
/// last word answered right, or 0 when the first is wrong, and every word at or below that band
/// starts at the top level. `onDone` gets the band; skipping is the dock's own button.
struct CheckStep: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onDone: (Int) -> Void
    @State private var questions: [Question] = []
    @State private var index = 0
    @State private var picked: Int?
    /// The band of the last word answered right.
    @State private var passed = 0
    /// Bumped on each right answer, for the success haptic.
    @State private var rights = 0

    struct Question: Identifiable {
        let word: Word
        let choices: [String]
        let answer: Int
        var id: String { word.id }
    }

    var body: some View {
        OnboardingPage(title: OnboardingCopy.Check.title, subtitle: OnboardingCopy.Check.subtitle) {
            ZStack(alignment: .topLeading) {
                if index < questions.count {
                    sheet(questions[index])
                        .id(questions[index].id)
                        .transition(.asymmetric(insertion: reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity),
                                                removal: .opacity.animation(LBMotion.leave)))
                }
            }
            .padding(.top, 14)
        }
        .animation(LBMotion.arrive, value: index)
        .sensoryFeedback(.success, trigger: rights) { _, _ in Haptics.isEnabled }
        .onAppear { if questions.isEmpty { questions = makeQuestions() } }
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
                    Button { pick(choice, in: question) } label: {
                        Text(meaning)
                            .font(.system(size: 16, weight: .medium))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(tinted(choice, question) ? LBColor.onAccent : LBColor.paperInk)
                            .padding(.horizontal, 12)
                            .frame(maxWidth: .infinity, minHeight: LBOnboard.answer)
                            .background(fill(choice, question),
                                        in: RoundedRectangle(cornerRadius: LBOnboard.optionCorner, style: .continuous))
                            .contentShape(RoundedRectangle(cornerRadius: LBOnboard.optionCorner, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                    .disabled(picked != nil)
                    .accessibilityIdentifier("placement-answer-\(choice)")
                }
            }
            .padding(.top, 18)
        }
        .foregroundStyle(LBColor.paperInk)
        .animation(LBMotion.arrive, value: picked)
    }

    private func tinted(_ choice: Int, _ question: Question) -> Bool {
        picked != nil && (choice == question.answer || choice == picked)
    }

    private func fill(_ choice: Int, _ question: Question) -> Color {
        guard let picked else { return LBColor.paperCard }
        if choice == question.answer { return LBColor.right }
        return choice == picked ? LBColor.accent : LBColor.paperCard
    }

    /// Shows the answer, then the next word after a beat, or the result on the first miss.
    private func pick(_ choice: Int, in question: Question) {
        picked = choice
        let right = choice == question.answer
        if right {
            passed = question.word.band.rawValue
            rights += 1
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            if right, index + 1 < questions.count {
                picked = nil
                index += 1
            } else {
                onDone(passed)
            }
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
