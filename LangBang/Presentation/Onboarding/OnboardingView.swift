import SwiftUI

/// First run, in TunnelVision's first-run shape: a welcome, then short steps with a back button
/// and progress on top and one white pill at the bottom, one decision per screen. Language, how
/// much you know, a short placement test, why, topics, a daily goal, the plan those add up to, a
/// reminder offer, and a first tap on a real sentence, so the feed's one gesture is learned before
/// it starts.
struct OnboardingView: View {
    enum Step: Int, CaseIterable { case welcome, language, level, placement, why, topics, goal, plan, reminder, tryIt }

    @Environment(AppModel.self) private var app
    @State private var step: Step = .welcome
    @State private var forward = true
    @State private var language = "ja"
    @State private var level: Level?
    @State private var reasons: [LearningReason] = []
    @State private var topics: [String] = []
    @State private var goal: DailyGoal = .steady
    @State private var reminder = ReminderTime(hour: 20, minute: 0)
    @State private var asking = false
    @State private var triedWord = false

    var body: some View {
        ZStack(alignment: .top) {
            LBColor.ink.ignoresSafeArea()
            VStack(spacing: 0) {
                if step != .welcome {
                    StepTopBar(progress: CGFloat(step.rawValue) / CGFloat(Step.allCases.count - 1)) { go(back: true) }
                        .padding(.horizontal, 14)
                }
                ZStack {
                    content
                        .id(step)
                        .transition(.asymmetric(
                            insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                            removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .onAppear {
            guard let start = app.options.onboardingStep, let jump = Step(rawValue: start) else { return }
            step = jump
            if jump.rawValue > Step.level.rawValue { level = .some }
            if jump.rawValue > Step.why.rawValue { reasons = [.travel, .anime] }
            if jump.rawValue > Step.topics.rawValue { topics = ["food", "anime"] }
            triedWord = app.options.triedWord
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 6) { actions }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .background(
                    LinearGradient(colors: [LBColor.ink.opacity(0), LBColor.ink], startPoint: .top, endPoint: .init(x: 0.5, y: 0.35))
                        .ignoresSafeArea(edges: .bottom)
                )
        }
    }

    @ViewBuilder private var content: some View {
        switch step {
        case .welcome:
            WelcomeStep()
        case .language:
            StepPage(title: "What do you want to learn?",
                     subtitle: "Japanese is live. The rest are on the way.") {
                VStack(spacing: 10) {
                    ForEach(Language.catalogue) { option in
                        let live = app.isLive(option)
                        SelectRow(selected: language == option.id, enabled: live,
                                  trailingNote: live ? nil : "Soon", identifier: "language-\(option.id)",
                                  action: { withAnimation(LBMotion.press) { language = option.id } }) {
                            GlyphTile(glyph: String(option.native.prefix(2)))
                        } label: {
                            Text(option.name)
                        } detail: {
                            Text(option.native)
                        }
                    }
                }
            }
        case .level:
            StepPage(title: "How much \(app.languageName(language)) do you know?",
                     subtitle: "This sets your subtitles. Change it any time.") {
                VStack(spacing: 10) {
                    ForEach(Level.allCases) { option in
                        SelectRow(selected: level == option, identifier: "level-\(option.rawValue)",
                                  action: { withAnimation(LBMotion.press) { level = option } }) {
                            GlyphTile(symbol: option.icon)
                        } label: {
                            Text(option.title)
                        } detail: {
                            Text(option.detail)
                        }
                    }
                }
            }
        case .placement:
            PlacementStep { band in
                app.setPlacement(band: band)
                go()
            }
        case .why:
            StepPage(title: "Why \(app.languageName(language))?",
                     subtitle: "Pick any. Your first clips follow from it.") {
                VStack(spacing: 10) {
                    ForEach(LearningReason.allCases) { option in
                        SelectRow(selected: reasons.contains(option), identifier: "reason-\(option.rawValue)",
                                  action: { toggle(option) }) {
                            GlyphTile(symbol: option.icon)
                        } label: {
                            Text(option.title)
                        } detail: {
                            Text(option.detail)
                        }
                    }
                }
            }
        case .topics:
            StepPage(title: "What do you like watching?",
                     subtitle: "Pick one or two. Every clip is one real sentence about it.") {
                TopicList(picked: $topics)
            }
        case .goal:
            StepPage(title: "How much a day?",
                     subtitle: "Small and every day beats long and once a week. Change it any time.") {
                VStack(spacing: 10) {
                    ForEach(DailyGoal.allCases) { option in
                        SelectRow(selected: goal == option, identifier: "goal-\(option.rawValue)",
                                  action: { withAnimation(LBMotion.press) { goal = option } }) {
                            GlyphTile(symbol: option.icon)
                        } label: {
                            Text(option.title)
                        } detail: {
                            Text(option.detail)
                        }
                    }
                }
            }
        case .plan:
            PlanStep(language: app.languageName(language), level: level ?? .some, reasons: reasons,
                     topics: topics.compactMap { app.library.topic($0)?.name }, about: app.topicPhrase(topics), goal: goal)
        case .reminder:
            ReminderStep(time: $reminder, about: app.topicPhrase(topics))
        case .tryIt:
            TryItStep(tapped: $triedWord)
        }
    }

    @ViewBuilder private var actions: some View {
        switch step {
        case .welcome:
            Button("Get started") { go() }
                .buttonStyle(PrimaryPillStyle())
                .accessibilityIdentifier("get-started")
        case .language:
            Button("Continue") { go() }
                .buttonStyle(PrimaryPillStyle())
                .accessibilityIdentifier("continue")
        case .level:
            Button("Continue") { go() }
                .buttonStyle(PrimaryPillStyle())
                .disabled(level == nil)
                .accessibilityIdentifier("continue")
        case .placement:
            Button("Skip, I'll start from the top") {
                app.setPlacement(band: app.library.study.placement.defaultResult)
                go()
            }
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(LBColor.textMuted)
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("skip-placement")
        case .why:
            Button("Continue") {
                // Reasons pick the first topics; a learner who already chose keeps their choice.
                if topics.isEmpty {
                    for topic in reasons.flatMap(\.topics) where !topics.contains(topic) && topics.count < 2 && app.library.topic(topic) != nil {
                        topics.append(topic)
                    }
                }
                go()
            }
                .buttonStyle(PrimaryPillStyle())
                .disabled(reasons.isEmpty)
                .accessibilityIdentifier("continue")
        case .topics:
            Button("Continue") { go() }
                .buttonStyle(PrimaryPillStyle())
                .disabled(topics.isEmpty)
                .accessibilityIdentifier("continue")
        case .goal:
            Button("Continue") { go() }
                .buttonStyle(PrimaryPillStyle())
                .accessibilityIdentifier("continue")
        case .plan:
            Button("That's my plan") { go() }
                .buttonStyle(PrimaryPillStyle())
                .accessibilityIdentifier("commit")
        case .reminder:
            Button("Remind me at \(reminder.label)") {
                guard !asking else { return }
                asking = true
                Task {
                    _ = await app.turnOnReminder(at: reminder)
                    asking = false
                    go()
                }
            }
                .buttonStyle(PrimaryPillStyle())
                .disabled(asking)
                .accessibilityIdentifier("remind-me")
            Button("Not now") { go() }
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(LBColor.textMuted)
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("skip-reminder")
        case .tryIt:
            Button("Start watching") { finish() }
                .buttonStyle(PrimaryPillStyle())
                .accessibilityIdentifier("start")
        }
    }

    private func go(back: Bool = false) {
        forward = !back
        withAnimation(LBMotion.arrive) {
            step = Step(rawValue: step.rawValue + (back ? -1 : 1)) ?? step
        }
    }

    private func finish() {
        withAnimation(LBMotion.arrive) {
            app.finishOnboarding(language: language, level: level ?? .some, topics: topics, reasons: reasons, goal: goal)
        }
    }

    private func toggle(_ reason: LearningReason) {
        withAnimation(LBMotion.press) {
            if let index = reasons.firstIndex(of: reason) { reasons.remove(at: index) } else { reasons.append(reason) }
        }
    }
}

/// Back button in a glass circle and a progress capsule, as in TunnelVision's question steps.
private struct StepTopBar: View {
    let progress: CGFloat
    let onBack: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(LBColor.text)
                    .frame(width: 40, height: 40)
                    .glassEffect(cornerRadius: 20, tint: .white.opacity(0.06), isInteractive: true)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Back")
            .accessibilityIdentifier("back")
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.12))
                    Capsule().fill(LBColor.text).frame(width: max(8, proxy.size.width * progress))
                }
            }
            .frame(height: 6)
            .animation(LBMotion.arrive, value: progress)
        }
        .frame(height: 48)
    }
}

/// A step's scrolling body: heading, then its rows.
private struct StepPage<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                StepHeading(title: title, subtitle: subtitle)
                content
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }
}

extension AppModel {
    func languageName(_ id: String) -> String { Language.named(id)?.name ?? "Japanese" }
}
