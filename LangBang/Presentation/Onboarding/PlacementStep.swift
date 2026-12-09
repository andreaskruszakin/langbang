import SwiftUI

/// The placement test in onboarding, on the same paper sheet as the round's tests: up to six
/// words from `study.json`, commonest first, each "What does X mean?" with four answers. It stops
/// at the first miss. The result is the band of the last word answered right, or 0 when the first
/// is wrong, and every word at or below that band starts at the top level. `onDone` gets the band;
/// skipping is the onboarding's own button.
struct PlacementStep: View {
    @Environment(AppModel.self) private var app
    let onDone: (Int) -> Void
    @State private var questions: [Question] = []
    @State private var index = 0
    @State private var picked: Int?
    /// The band of the last word answered right.
    @State private var passed = 0

    struct Question: Identifiable {
        let word: Word
        let choices: [String]
        let answer: Int
        var id: String { word.id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            StepHeading(title: "Let's see what you know",
                        subtitle: "A few words, commonest first. Stop at the first one you don't know.")
                .padding(.horizontal, 20)
                .padding(.top, 20)
            if index < questions.count {
                sheet(questions[index])
                    .id(questions[index].id)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .opacity))
                    .padding(.horizontal, 16)
            }
            Spacer(minLength: 0)
        }
        .animation(LBMotion.arrive, value: index)
        .onAppear { if questions.isEmpty { questions = makeQuestions() } }
        .accessibilityIdentifier("placement")
    }

    private func sheet(_ question: Question) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("Check \(index + 1) of \(questions.count)")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(LBColor.paperMuted)
            Text("What does \(Text(question.word.written).font(LBFont.japanese(22, weight: .bold))) mean?")
                .font(.system(size: 22, weight: .semibold))
                .accessibilityIdentifier("placement-question")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(Array(question.choices.enumerated()), id: \.offset) { choice, meaning in
                    Button { pick(choice, in: question) } label: {
                        Text(meaning)
                            .font(.system(size: 16, weight: .medium))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(tinted(choice, question) ? Color.white : LBColor.paperInk)
                            .padding(.horizontal, 14)
                            .frame(maxWidth: .infinity)
                            .frame(height: 72)
                            .background(fill(choice, question), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                    .disabled(picked != nil)
                    .accessibilityIdentifier("placement-answer-\(choice)")
                }
            }
        }
        .foregroundStyle(LBColor.paperInk)
        .padding(20)
        .background(LBColor.paper, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .animation(LBMotion.arrive, value: picked)
    }

    private func tinted(_ choice: Int, _ question: Question) -> Bool {
        picked != nil && (choice == question.answer || choice == picked)
    }

    private func fill(_ choice: Int, _ question: Question) -> Color {
        guard let picked else { return LBColor.paperFill }
        if choice == question.answer { return LBColor.right }
        return choice == picked ? LBColor.accent : LBColor.paperFill
    }

    /// Shows the answer, then the next word after a beat, or the result on the first miss.
    private func pick(_ choice: Int, in question: Question) {
        picked = choice
        let right = choice == question.answer
        if right { passed = question.word.band.rawValue }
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
