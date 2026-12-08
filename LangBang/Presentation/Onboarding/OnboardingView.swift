import SwiftUI

/// First run, in TunnelVision's first-run shape: a welcome, then four short steps with a back
/// button and progress on top and one white pill at the bottom. Language, how much you know,
/// topics, and a first tap on a real sentence, so the feed's one gesture is learned before it starts.
struct OnboardingView: View {
    enum Step: Int, CaseIterable { case welcome, language, level, topics, tryIt }

    @Environment(AppModel.self) private var app
    @State private var step: Step = .welcome
    @State private var forward = true
    @State private var language = "ja"
    @State private var level: Level?
    @State private var topics: [String] = []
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
            if jump.rawValue > Step.topics.rawValue { topics = ["food"] }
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
        case .topics:
            StepPage(title: "What do you like watching?",
                     subtitle: "Pick one or two. Every clip is one real sentence about it.") {
                TopicList(picked: $topics)
            }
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
        case .topics:
            Button("Continue") { go() }
                .buttonStyle(PrimaryPillStyle())
                .disabled(topics.isEmpty)
                .accessibilityIdentifier("continue")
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
            app.finishOnboarding(language: language, level: level ?? .some, topics: topics)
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
