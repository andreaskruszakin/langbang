import Observation
import SwiftUI

/// Onboarding's answers, where the learner is in it, and what Bang is doing. `OnboardingView` draws
/// one step at a time from this, with Bang above it; the steps read and write the answers and cue
/// Bang through it. Nothing is stored until Ready hands the answers to `AppModel.finishOnboarding`,
/// except the placement band (written as the test ends) and the reminder (scheduled when the phone
/// allows it).
@MainActor
@Observable
final class OnboardingFlow {
    /// The fourteen screens, in ONBOARDING.md's order. The raw value is the `-onboardingStep` number.
    enum Step: Int, CaseIterable {
        case hello, language, level, check, why, goodNews, howItWorks, topics, daily, building, result, reviews, reminder,
             ready
    }

    /// Bang's places (ONBOARDING.md, "Bang is the host"). On Hello he is drawn inside the screen,
    /// as glass over the pills, so the host stays hidden there and flies out from the same spot.
    enum BangPlace { case hello, question, news, building }

    /// The one-off moves Bang makes. Each new `BangCue` plays its move once.
    enum BangMove { case talk, hop, no }

    struct BangCue: Equatable {
        let move: BangMove
        let count: Int
    }

    /// A burst of small bangs thrown from a point in the onboarding's coordinate space.
    struct Burst: Identifiable, Equatable {
        let id: Int
        let origin: CGPoint
        let pieces: Int
    }

    private(set) var step: Step = .hello

    var language = "ja"
    var levelChoice: LevelChoice?
    var reasons: [LearningReason] = []
    var topics: [String] = []
    /// Nil until the learner picks on Daily, so the button there sleeps until then.
    var goalChoice: DailyGoal?
    var goal: DailyGoal { goalChoice ?? .three }
    var reminder = ReminderTime(hour: 20, minute: 0)
    /// Set once the phone allowed the reminder, for Ready's read back.
    var reminderOn = false
    /// True while the phone's permission prompt is up, so the button can't ask twice.
    var asking = false
    /// Ready's card: face down, then turned over by the last button.
    var flipped = false
    /// Ready's card's centre, where the last button's burst comes from.
    var readyCard: CGPoint = .zero
    /// True while the last button is held: the whole screen trembles.
    var trembling = false

    /// What Bang is saying, and a count that goes up each time it changes, so his bubble pops.
    private(set) var line = ""
    private(set) var lineCount = 0
    private(set) var cue = BangCue(move: .talk, count: 0)
    private var pokes = 0
    private(set) var bursts: [Burst] = []
    private var burstCount = 0

    /// A move waiting on a beat (Hello's burst, Check's answer, "Not now"). Any other move cancels
    /// it, so tapping fast never lands two screens on.
    private var pending: Task<Void, Never>?
    /// When the current screen arrived. The next screen's button mounts under the finger, so a
    /// second tap inside the page move would land one screen further.
    @ObservationIgnored private var arrived = Date.distantPast

    /// Topics the bundle has clips for. Reasons only pick from these.
    private let liveTopics: Set<String>

    init(liveTopics: Set<String>, jumpTo start: Int? = nil) {
        self.liveTopics = liveTopics
        guard let start, let jump = Step(rawValue: start) else {
            return
        }
        // Stills and UI tests open on a later step with the answers before it filled in.
        step = jump
        if jump.rawValue > Step.level.rawValue { levelChoice = .fewWords }
        if jump.rawValue > Step.why.rawValue { reasons = [.anime, .people] }
        if jump.rawValue > Step.topics.rawValue { topics = ["food", "tokyo"] }
        if jump.rawValue > Step.daily.rawValue { goalChoice = .three }
        line = Self.opening(jump, goal: goal)
    }

    /// 12% on Language to 100% on Ready, in equal steps. Hello has no bar.
    var progress: CGFloat {
        guard step != .hello else { return 0 }
        let last = CGFloat(Step.allCases.count - 2)
        return 0.12 + 0.88 * CGFloat(step.rawValue - 1) / last
    }

    var bangPlace: BangPlace {
        switch step {
        case .hello: .hello
        case .goodNews: .news
        case .building: .building
        default: .question
        }
    }

    /// Whether the main button is awake. Asleep, it is gray and a tap gets "Pick one first".
    var canContinue: Bool {
        switch step {
        case .level: levelChoice != nil
        case .why: !reasons.isEmpty
        case .topics: !topics.isEmpty
        case .daily: goalChoice != nil
        case .reminder: !asking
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
        move(to: step == .level && skipsCheck ? .why : Step(rawValue: step.rawValue + 1))
    }

    /// A learner who says "We just met" knows no words yet, so the word check is skipped.
    var skipsCheck: Bool { levelChoice == .justMet }

    /// Back one step. From Result it goes to Daily: Building moves on by itself, so landing on it
    /// would push the learner forward again. From Why it skips the check the learner never saw.
    func back() {
        switch step {
        case .result: move(to: .daily)
        case .why where skipsCheck: move(to: .level)
        default: move(to: Step(rawValue: step.rawValue - 1))
        }
    }

    /// Moves on after `delay`, unless something else moves first.
    func next(after delay: Duration) {
        pending?.cancel()
        let from = step
        pending = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self, self.step == from else { return }
            self.pending = nil
            withAnimation(LBMotion.onboard) { self.next() }
        }
    }

    /// Whether a move is waiting or still landing, so a quick second tap does nothing.
    var isMoving: Bool {
        pending != nil || Date.now.timeIntervalSince(arrived) < LBOnboard.Dials.pageMove
    }

    func toggle(_ reason: LearningReason) -> Bool {
        if let index = reasons.firstIndex(of: reason) {
            reasons.remove(at: index)
            return false
        }
        reasons.append(reason)
        return true
    }

    func toggleTopic(_ id: String) -> Bool {
        topics = TopicList.toggling(id, in: topics)
        return topics.contains(id)
    }

    /// Ready's top card turns over to the first word, from the last button or a tap on the card.
    /// `charged` (0...1) sets how many small bangs fly.
    func turnCard(charged: Double) {
        guard !flipped else { return }
        Haptics.stopRise()
        OnboardHaptic.thud.play()
        trembling = false
        burst(at: readyCard, pieces: 16 + Int((34 * charged).rounded()))
        flipped = true
    }

    // MARK: Bang

    /// Bang says `text`; his bubble pops with it, and VoiceOver reads it.
    func say(_ text: String) {
        guard !text.isEmpty else { return }
        line = text
        lineCount += 1
        AccessibilityNotification.Announcement(text).post()
    }

    func act(_ move: BangMove) {
        cue = BangCue(move: move, count: cue.count + 1)
    }

    /// Bang was tapped: a hop and the next of his three lines.
    func poke() {
        act(.hop)
        say(OnboardingCopy.pokes[pokes % OnboardingCopy.pokes.count])
        pokes += 1
    }

    /// Throws `pieces` small bangs from `origin`. They clear themselves after a second.
    func burst(at origin: CGPoint, pieces: Int) {
        burstCount += 1
        let burst = Burst(id: burstCount, origin: origin, pieces: pieces)
        bursts.append(burst)
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1200))
            self?.bursts.removeAll { $0.id == burst.id }
        }
    }

    /// What Bang says as a screen arrives. Screens he doesn't talk on keep the last line, which
    /// his hidden bubble never shows.
    static func opening(_ step: Step, goal: DailyGoal) -> String {
        switch step {
        case .language: OnboardingCopy.LanguageStep.say
        case .level: OnboardingCopy.LevelStep.say
        case .check: OnboardingCopy.Check.say
        case .why: OnboardingCopy.Why.say
        case .howItWorks: OnboardingCopy.HowItWorks.say
        case .topics: OnboardingCopy.Topics.say
        case .daily: OnboardingCopy.Daily.say
        case .result: OnboardingCopy.ResultStep.say(goal)
        case .reviews: OnboardingCopy.Reviews.say
        case .reminder: OnboardingCopy.Reminder.say
        case .ready: OnboardingCopy.Ready.say
        case .hello, .goodNews, .building: ""
        }
    }

    private func move(to target: Step?) {
        guard let target else { return }
        pending?.cancel()
        pending = nil
        flipped = false
        trembling = false
        step = target
        arrived = .now
        let opening = Self.opening(target, goal: goal)
        if !opening.isEmpty {
            say(opening)
            act(.talk)
        }
    }
}
