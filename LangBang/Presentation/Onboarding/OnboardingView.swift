import SwiftUI

/// First run, on paper, in TunnelVision's shape (ONBOARDING.md): Hello, then twelve steps with a
/// back button and a progress track on top and the red button pinned to the bottom. The steps
/// push in from the right going forward and from the left going back; each one's heading and
/// options rise in 40 ms apart. Ready hands the answers to `AppModel.finishOnboarding`, and the
/// feed opens on the first word's card.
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
            flow = OnboardingFlow(liveTopics: Set(app.library.topics.map(\.id)), jumpTo: app.options.onboardingStep)
        }
    }
}

/// The scaffold around the current step. Split from `OnboardingView` so the flow it reads is never
/// optional.
private struct OnboardingSteps: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let flow: OnboardingFlow

    var body: some View {
        VStack(spacing: 0) {
            if flow.step != .hello {
                OnboardingTopBar(progress: flow.progress) { move { flow.back() } }
                    .transition(.opacity)
            }
            ZStack {
                step
                    .id(flow.step)
                    .transition(push)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 6) { dock }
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
        .foregroundStyle(LBColor.paperInk)
        .sensoryFeedback(.selection, trigger: flow.picks) { _, _ in Haptics.isEnabled }
        .sensoryFeedback(.impact(weight: .medium), trigger: flow.presses) { _, _ in Haptics.isEnabled }
    }

    /// Forward pushes in from the trailing edge and back from the leading edge. Arrivals spring
    /// in; the leaving step goes quicker. Reduce Motion cross-fades.
    private var push: AnyTransition {
        guard !reduceMotion else {
            return .asymmetric(insertion: .opacity.animation(LBMotion.arrive), removal: .opacity.animation(LBMotion.leave))
        }
        return .asymmetric(
            insertion: .move(edge: flow.forward ? .trailing : .leading).combined(with: .opacity).animation(LBMotion.arrive),
            removal: .move(edge: flow.forward ? .leading : .trailing).combined(with: .opacity).animation(LBMotion.leave))
    }

    private func move(_ change: () -> Void) {
        withAnimation(LBMotion.arrive, change)
    }

    // MARK: Steps

    @ViewBuilder private var step: some View {
        switch flow.step {
        case .hello:
            HelloStep()
        case .language:
            OnboardingPage(title: OnboardingCopy.LanguageStep.title, subtitle: OnboardingCopy.LanguageStep.subtitle) {
                VStack(spacing: LBOnboard.optionGap) {
                    ForEach(Language.catalogue) { option in
                        let live = app.isLive(option)
                        OptionRow(selected: flow.language == option.id, enabled: live,
                                  note: live ? nil : OnboardingCopy.LanguageStep.soon, identifier: "language-\(option.id)",
                                  action: { flow.picked(); flow.language = option.id }) {
                            HStack(spacing: 8) {
                                Text(option.native).font(LBFont.japanese(17, weight: .semibold))
                                Text(option.name)
                            }
                        }
                    }
                }
            }
        case .level:
            OnboardingPage(title: OnboardingCopy.LevelStep.title, subtitle: OnboardingCopy.LevelStep.subtitle) {
                VStack(spacing: LBOnboard.optionGap) {
                    ForEach(LevelChoice.allCases) { choice in
                        OptionRow(selected: flow.levelChoice == choice, identifier: "level-\(choice.rawValue)",
                                  action: { flow.picked(); flow.levelChoice = choice }) {
                            Text(OnboardingCopy.level(choice))
                        }
                    }
                }
            }
        case .check:
            CheckStep { band in
                app.setPlacement(band: band)
                move { flow.next() }
            }
        case .why:
            OnboardingPage(title: OnboardingCopy.Why.title, subtitle: OnboardingCopy.Why.subtitle) {
                VStack(spacing: LBOnboard.optionGap) {
                    ForEach(OnboardingCopy.reasons, id: \.reason) { option in
                        OptionRow(selected: flow.reasons.contains(option.reason), identifier: "reason-\(option.reason.rawValue)",
                                  action: { flow.toggle(option.reason) }) {
                            Text(option.label)
                        }
                    }
                }
            }
        case .goodNews:
            GoodNewsStep(serious: flow.levelChoice == .serious)
        case .howItWorks:
            HowItWorksStep()
        case .topics:
            OnboardingPage(title: OnboardingCopy.Topics.title, subtitle: OnboardingCopy.Topics.subtitle) {
                FlowLayout(spacing: LBOnboard.optionGap, lineSpacing: LBOnboard.optionGap, leading: true) {
                    ForEach(app.library.topics) { topic in
                        ChoiceChip(glyph: topic.glyph, name: topic.name, selected: flow.topics.contains(topic.id),
                                   identifier: "topic-\(topic.id)", action: { flow.toggleTopic(topic.id) })
                    }
                    ForEach(OnboardingSamples.soonTopics, id: \.name) { topic in
                        ChoiceChip(glyph: topic.glyph, name: OnboardingCopy.Topics.soon(topic.name), selected: false,
                                   enabled: false, identifier: "topic-soon-\(topic.name)", action: {})
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .daily:
            OnboardingPage(title: OnboardingCopy.Daily.title, subtitle: OnboardingCopy.Daily.subtitle) {
                VStack(spacing: LBOnboard.optionGap) {
                    ForEach(DailyGoal.allCases) { goal in
                        OptionRow(selected: flow.goal == goal, identifier: "goal-\(goal.rawValue)",
                                  action: { flow.picked(); flow.goal = goal }) {
                            OptionLabel(title: OnboardingCopy.Daily.name(goal), detail: OnboardingCopy.Daily.detail(goal))
                        }
                    }
                }
            }
        case .building:
            BuildingStep { move { flow.next() } }
        case .result:
            ResultStep(goal: flow.goal)
        case .reviews:
            ReviewsStep()
        case .reminder:
            ReminderStep(time: Binding(get: { flow.reminder }, set: { flow.reminder = $0 }),
                         word: app.newestWord?.written, onPick: flow.picked)
        case .ready:
            ReadyStep(flow: flow) { finish() }
        }
    }

    // MARK: Buttons

    @ViewBuilder private var dock: some View {
        switch flow.step {
        case .hello:
            main(OnboardingCopy.Hello.button, id: "get-started")
        case .check:
            Button(OnboardingCopy.Check.skip) {
                app.setPlacement(band: app.library.study.placement.defaultResult)
                move { flow.next() }
            }
            .buttonStyle(PaperTextButtonStyle())
            .accessibilityIdentifier("skip-placement")
        case .building:
            EmptyView()
        case .result:
            main(OnboardingCopy.ResultStep.button, id: "commit")
        case .howItWorks:
            main(OnboardingCopy.HowItWorks.button, id: "got-it")
        case .reminder:
            Button(OnboardingCopy.Reminder.skip) { move { flow.next() } }
                .buttonStyle(PaperTextButtonStyle())
                .accessibilityIdentifier("skip-reminder")
            Button(OnboardingCopy.Reminder.button(flow.reminder.label)) { askForReminder() }
                .buttonStyle(BangPillStyle())
                .disabled(!flow.canContinue)
                .accessibilityIdentifier("remind-me")
        case .ready:
            Button(OnboardingCopy.Ready.button) {
                flow.press()
                flow.flipping = true
            }
            .buttonStyle(BangPillStyle())
            .disabled(!flow.canContinue)
            .accessibilityIdentifier("start")
        default:
            main(OnboardingCopy.continueButton, id: "continue")
        }
    }

    /// The red button that moves on.
    private func main(_ title: String, id: String) -> some View {
        Button(title) {
            flow.press()
            move { flow.next() }
        }
        .buttonStyle(BangPillStyle())
        .disabled(!flow.canContinue)
        .accessibilityIdentifier(id)
    }

    /// Asks the phone, schedules the reminder the way Settings does, and moves on whatever it says.
    private func askForReminder() {
        guard !flow.asking else { return }
        flow.press()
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

extension AppModel {
    func languageName(_ id: String) -> String { Language.named(id)?.name ?? "Japanese" }
}
