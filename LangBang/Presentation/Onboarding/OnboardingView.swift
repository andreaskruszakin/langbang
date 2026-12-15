import SwiftUI

/// First run, on paper, hosted by Bang (ONBOARDING.md, "Fun pass", voice A): Hello, then thirteen
/// screens with a back button, a warming track and the main button pinned to the bottom. The old
/// screen leaves in 160 ms; the new one's headline lands word by word and its pieces rise in after
/// it. Bang is drawn above every screen and answers what the learner does. Ready hands the answers
/// to `AppModel.finishOnboarding`, and the feed opens on the first word's card.
struct OnboardingView: View {
    @Environment(AppModel.self) private var app
    @State private var flow: OnboardingFlow?

    var body: some View {
        ZStack(alignment: .top) {
            LBColor.paper.ignoresSafeArea()
            if let flow { OnboardingSteps(flow: flow) }
        }
        .onAppear {
            guard flow == nil else { return }
            // Started now, so the first tap's buzz isn't late by the engine's start-up time.
            Haptics.warmUp()
            let start = app.choosingLevelAgain ? OnboardingFlow.Step.level.rawValue : app.options.onboardingStep
            flow = OnboardingFlow(liveTopics: Set(app.library.topics.map(\.id)), jumpTo: start)
        }
    }
}

/// The scaffold around the current step. Split from `OnboardingView` so the flow it reads is never
/// optional.
private struct OnboardingSteps: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let flow: OnboardingFlow
    /// The main button's frame, where Hello's burst comes from.
    @State private var buttonFrame: CGRect = .zero

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                step
                    .id(flow.step)
                    .transition(change)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                OnboardingTopBar(progress: flow.progress, screen: flow.step.rawValue) { back() }
                    .opacity(flow.step == .hello ? 0 : 1)
                    .allowsHitTesting(flow.step != .hello)
                    .accessibilityHidden(flow.step == .hello)
                    .animation(.easeOut(duration: 0.2), value: flow.step == .hello)
                OnboardingHost(flow: flow, width: proxy.size.width)
                OnboardingBursts(bursts: flow.bursts)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 6) { dock }
                .id(flow.step)
                .padding(.horizontal, LBOnboard.gutter)
                .padding(.top, 12)
                .padding(.bottom, LBOnboard.dockBottom)
                .background(alignment: .top) {
                    // Paper under the button, fading out above it, so a step that scrolls slides
                    // under it and stays readable.
                    LinearGradient(stops: [.init(color: LBColor.paper.opacity(0), location: 0),
                                           .init(color: LBColor.paper, location: 0.25)],
                                   startPoint: .top, endPoint: .bottom)
                        .padding(.top, -24)
                        .ignoresSafeArea(edges: .bottom)
                }
        }
        .coordinateSpace(.named(OnboardingSpace.name))
        .modifier(Tremble(active: flow.trembling))
        .foregroundStyle(LBColor.paperInk)
    }

    /// The leaving screen fades and lifts 10 points in 160 ms; the arriving one shows at once and
    /// its pieces rise in on their own. Reduce Motion cross-fades.
    private var change: AnyTransition {
        guard !reduceMotion else {
            return .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.25)),
                               removal: .opacity.animation(.easeIn(duration: 0.16)))
        }
        return .asymmetric(insertion: .identity,
                           removal: .modifier(active: Leaving(gone: true), identity: Leaving(gone: false))
                               .animation(LBMotion.screenLeave))
    }

    private func move(_ change: () -> Void) {
        withAnimation(reduceMotion ? .easeOut(duration: 0.25) : LBMotion.onboard, change)
    }

    private func back() {
        guard !flow.isMoving else { return }
        OnboardHaptic.tick.play()
        move { flow.back() }
    }

    // MARK: Steps

    @ViewBuilder private var step: some View {
        switch flow.step {
        case .hello:
            HelloStep(flow: flow)
        case .language:
            QuestionPage(title: OnboardingCopy.LanguageStep.title) {
                VStack(spacing: LBOnboard.optionGap) {
                    ForEach(Array(Language.catalogue.enumerated()), id: \.element.id) { index, option in
                        let live = app.isLive(option)
                        OptionRow(selected: flow.language == option.id, ready: live,
                                  note: live ? nil : OnboardingCopy.LanguageStep.soon, identifier: "language-\(option.id)",
                                  action: { pickLanguage(option.id, live: live) }) {
                            HStack(spacing: 8) {
                                Text(option.native).font(LBFont.japanese(17, weight: .semibold))
                                Text(option.name)
                            }
                        }
                        .onboardingRise(index + 1)
                    }
                }
            }
        case .level:
            QuestionPage(title: OnboardingCopy.LevelStep.title) {
                VStack(spacing: LBOnboard.optionGap) {
                    ForEach(Array(LevelChoice.allCases.enumerated()), id: \.element) { index, choice in
                        OptionRow(selected: flow.levelChoice == choice, icon: choice.icon, identifier: "level-\(choice.rawValue)",
                                  action: { answer(OnboardingCopy.LevelStep.answer(choice)) { flow.levelChoice = choice } }) {
                            Text(OnboardingCopy.level(choice))
                        }
                        .onboardingRise(index + 1)
                    }
                }
            }
        case .check:
            CheckStep(flow: flow) { band in
                app.setPlacement(band: band)
                move { flow.next() }
            }
        case .why:
            QuestionPage(title: OnboardingCopy.Why.title) {
                VStack(spacing: LBOnboard.optionGap) {
                    ForEach(Array(OnboardingCopy.reasons.enumerated()), id: \.element.reason) { index, option in
                        OptionRow(selected: flow.reasons.contains(option.reason), icon: option.icon,
                                  identifier: "reason-\(option.reason.rawValue)",
                                  action: { toggle(added: flow.toggle(option.reason), answer: option.answer) }) {
                            Text(option.label)
                        }
                        .onboardingRise(index + 1)
                    }
                }
            }
        case .goodNews:
            GoodNewsStep(serious: flow.levelChoice == .serious)
        case .howItWorks:
            HowItWorksStep()
        case .topics:
            QuestionPage(title: OnboardingCopy.Topics.title) {
                FlowLayout(spacing: LBOnboard.optionGap, lineSpacing: LBOnboard.optionGap, leading: true) {
                    ForEach(Array(app.library.topics.enumerated()), id: \.element.id) { index, topic in
                        ChoiceChip(glyph: topic.glyph, name: topic.name, selected: flow.topics.contains(topic.id),
                                   identifier: "topic-\(topic.id)",
                                   action: { toggle(added: flow.toggleTopic(topic.id), answer: OnboardingCopy.Topics.answer(topic.id)) })
                            .onboardingRise(index + 1)
                    }
                    ForEach(Array(OnboardingSamples.soonTopics.enumerated()), id: \.element.name) { index, topic in
                        ChoiceChip(glyph: topic.glyph, name: OnboardingCopy.Topics.soon(topic.name), selected: false,
                                   ready: false, identifier: "topic-soon-\(topic.name)",
                                   action: { refuse(OnboardingCopy.Topics.notReady) })
                            .onboardingRise(app.library.topics.count + index + 1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .daily:
            QuestionPage(title: OnboardingCopy.Daily.title) {
                VStack(spacing: LBOnboard.optionGap) {
                    ForEach(Array(DailyGoal.allCases.enumerated()), id: \.element) { index, goal in
                        OptionRow(selected: flow.goalChoice == goal, icon: goal.onboardIcon, identifier: "goal-\(goal.rawValue)",
                                  action: { answer(OnboardingCopy.Daily.answer(goal)) { flow.goalChoice = goal } }) {
                            OptionLabel(title: OnboardingCopy.Daily.name(goal), detail: OnboardingCopy.Daily.detail(goal))
                        }
                        .onboardingRise(index + 1)
                    }
                }
            }
        case .building:
            BuildingStep { move { flow.next() } }
        case .result:
            ResultStep(flow: flow)
        case .reviews:
            ReviewsStep()
        case .reminder:
            ReminderStep(time: Binding(get: { flow.reminder }, set: { flow.reminder = $0 }),
                         word: app.newestWord?.written)
        case .ready:
            ReadyStep(flow: flow)
        }
    }

    // MARK: Answers

    /// A single-choice pick: a tick, Bang hops and answers.
    private func answer(_ line: String, pick: () -> Void) {
        OnboardHaptic.tick.play()
        pick()
        flow.act(.hop)
        flow.say(line)
    }

    /// A pick on Why or Topics. Bang answers what was added and stays quiet when one is dropped.
    private func toggle(added: Bool, answer: String) {
        OnboardHaptic.tick.play()
        guard added else { return }
        flow.act(.hop)
        flow.say(answer)
    }

    private func pickLanguage(_ id: String, live: Bool) {
        guard live else {
            refuse(OnboardingCopy.LanguageStep.notReady)
            return
        }
        answer(OnboardingCopy.LanguageStep.picked) { flow.language = id }
    }

    /// Something that isn't ready yet, or a button still asleep: Bang shakes his head and says why.
    private func refuse(_ line: String) {
        OnboardHaptic.nope.play()
        flow.act(.no)
        flow.say(line)
    }

    // MARK: Buttons

    @ViewBuilder private var dock: some View {
        switch flow.step {
        case .hello:
            main(OnboardingCopy.Hello.button, id: "get-started") {
                flow.burst(at: CGPoint(x: buttonFrame.midX, y: buttonFrame.midY), pieces: 22)
                flow.next(after: .milliseconds(260))
            }
        case .check:
            Button(OnboardingCopy.Check.skip) {
                OnboardHaptic.tick.play()
                app.setPlacement(band: app.library.study.placement.defaultResult)
                move { flow.next() }
            }
            .buttonStyle(PaperTextButtonStyle())
            .accessibilityIdentifier("skip-placement")
            .onboardingRise(6)
        case .building:
            EmptyView()
        case .result:
            main(OnboardingCopy.ResultStep.button, id: "commit")
        case .howItWorks:
            main(OnboardingCopy.HowItWorks.button, id: "got-it")
        case .reminder:
            Button(OnboardingCopy.Reminder.skip) {
                guard !flow.isMoving else { return }
                OnboardHaptic.tick.play()
                flow.act(.no)
                flow.say(OnboardingCopy.Reminder.skipped)
                flow.next(after: .milliseconds(1100))
            }
            .buttonStyle(PaperTextButtonStyle())
            .accessibilityIdentifier("skip-reminder")
            .onboardingRise(6)
            main(OnboardingCopy.Reminder.button(flow.reminder.label), id: "remind-me") { askForReminder() }
        case .ready:
            ReadyButton(flow: flow, onFinish: finish)
                .onboardingRise(7)
        case .level:
            main(OnboardingCopy.continueButton, id: "continue") {
                // "We just met": no check to take, and no word starts as known.
                if flow.skipsCheck { app.setPlacement(band: 0) }
                move { flow.next() }
            }
        default:
            main(OnboardingCopy.continueButton, id: "continue")
        }
    }

    /// The main button. A tap plays Ba-bang, then `then`, or moves on.
    private func main(_ title: String, id: String, then: (() -> Void)? = nil) -> some View {
        MainButton(title: title, awake: flow.canContinue, identifier: id) {
            guard !flow.isMoving else { return }
            OnboardHaptic.baBang.play()
            if let then { then() } else { move { flow.next() } }
        } asleep: {
            refuse(OnboardingCopy.asleep)
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(OnboardingSpace.name)) } action: { buttonFrame = $0 }
        .onboardingRise(7)
    }

    /// Asks the phone, schedules the reminder the way Settings does, and moves on whatever it says.
    private func askForReminder() {
        guard !flow.asking else { return }
        flow.asking = true
        Task {
            flow.reminderOn = await app.turnOnReminder(at: flow.reminder)
            flow.asking = false
            move { flow.next() }
        }
    }

    private func finish() {
        withAnimation(LBMotion.arrive) {
            app.finishOnboarding(language: flow.language, level: flow.levelChoice?.level ?? .some, topics: flow.topics,
                                 reasons: flow.reasons, goal: flow.goal)
        }
    }
}

/// The named space Bang, the bursts and the buttons measure in.
enum OnboardingSpace {
    static let name = "onboarding"
}

/// The leaving screen: faded, 10 points up and a touch smaller.
private struct Leaving: ViewModifier {
    let gone: Bool

    func body(content: Content) -> some View {
        content
            .opacity(gone ? 0 : 1)
            .scaleEffect(gone ? 0.985 : 1)
            .offset(y: gone ? -10 : 0)
    }
}

/// The screen shaking a pixel or so each way while Ready's last button is held.
private struct Tremble: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 0.04, paused: !active)) { context in
            let side: CGFloat = Int(context.date.timeIntervalSinceReferenceDate / 0.04) % 2 == 0 ? 1 : -1
            content.offset(x: active ? 1.2 * side : 0, y: active ? -0.8 * side : 0)
        }
    }
}

extension AppModel {
    func languageName(_ id: String) -> String { Language.named(id)?.name ?? "Japanese" }
}
