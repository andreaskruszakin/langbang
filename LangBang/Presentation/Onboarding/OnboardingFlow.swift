import Observation
import SwiftUI

/// Onboarding's answers and where the learner is in it. `OnboardingView` draws one step at a time
/// from this; the steps read and write the answers through it. Nothing is stored until Ready hands
/// the answers to `AppModel.finishOnboarding`, except the placement band (written as the test ends)
/// and the reminder (scheduled when the phone allows it).
@MainActor
@Observable
final class OnboardingFlow {
    /// The fourteen screens, in ONBOARDING.md's order. The raw value is the `-onboardingStep` number.
    enum Step: Int, CaseIterable {
        case hello, language, level, check, why, goodNews, howItWorks, topics, daily, building, result, reviews, reminder,
             ready
    }

    private(set) var step: Step = .hello
    /// Which way the last move went, for the push transition.
    private(set) var forward = true

    var language = "ja"
    var levelChoice: LevelChoice?
    var reasons: [LearningReason] = []
    var topics: [String] = []
    var goal: DailyGoal = .three
    var reminder = ReminderTime(hour: 20, minute: 0)
    /// Set once the phone allowed the reminder, for Ready's read back.
    var reminderOn = false
    /// True while the phone's permission prompt is up, so the button can't ask twice.
    var asking = false
    /// Set by Ready's button; Ready turns its card over, then finishes.
    var flipping = false

    /// Bumped on every pick, so the root view ticks once per pick.
    private(set) var picks = 0
    /// Bumped on every press of the main button, for its medium impact.
    private(set) var presses = 0

    /// Topics the bundle has clips for. Reasons only pick from these.
    private let liveTopics: Set<String>

    init(liveTopics: Set<String>, jumpTo start: Int? = nil) {
        self.liveTopics = liveTopics
        guard let start, let jump = Step(rawValue: start) else { return }
        // Stills and UI tests open on a later step with the answers before it filled in.
        step = jump
        if jump.rawValue > Step.level.rawValue { levelChoice = .fewWords }
        if jump.rawValue > Step.why.rawValue { reasons = [.anime, .people] }
        if jump.rawValue > Step.topics.rawValue { topics = ["food", "tokyo"] }
    }

    /// 12% on Language to 100% on Ready, in equal steps. Hello has no bar.
    var progress: CGFloat {
        guard step != .hello else { return 0 }
        let last = CGFloat(Step.allCases.count - 2)
        return 0.12 + 0.88 * CGFloat(step.rawValue - 1) / last
    }

    /// Whether the main button can move on from this step.
    var canContinue: Bool {
        switch step {
        case .level: levelChoice != nil
        case .why: !reasons.isEmpty
        case .topics: !topics.isEmpty
        case .reminder: !asking
        case .ready: !flipping
        default: true
        }
    }

    func next() {
        // Reasons pick the first topics; a learner who already chose keeps their choice.
        if step == .why, topics.isEmpty {
            topics = Array(reasons.flatMap(\.topics).reduce(into: [String]()) { list, topic in
                if liveTopics.contains(topic), !list.contains(topic) { list.append(topic) }
            }.prefix(2))
        }
        move(to: Step(rawValue: step.rawValue + 1))
    }

    /// Back one step. From Result it goes to Daily: Building moves on by itself, so landing on it
    /// would push the learner forward again.
    func back() {
        move(to: step == .result ? .daily : Step(rawValue: step.rawValue - 1), forward: false)
    }

    /// The main button was pressed: a medium impact, then whatever the step does.
    func press() { presses += 1 }

    /// An option was picked: one selection tick.
    func picked() { picks += 1 }

    func toggle(_ reason: LearningReason) {
        picked()
        if let index = reasons.firstIndex(of: reason) { reasons.remove(at: index) } else { reasons.append(reason) }
    }

    func toggleTopic(_ id: String) {
        picked()
        topics = TopicList.toggling(id, in: topics)
    }

    private func move(to target: Step?, forward: Bool = true) {
        guard let target else { return }
        self.forward = forward
        flipping = false
        step = target
    }
}
