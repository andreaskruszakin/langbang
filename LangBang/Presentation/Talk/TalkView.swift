import SwiftUI

/// The third tab: say your saved words out loud to Bang, a voice agent, and hear them back in use.
/// One red orb carries the screen. It sits still until a conversation starts, then swells with
/// whoever is talking. `-talkBang` swaps the orb for the glass bang character (`TalkBang`).
struct TalkView: View {
    @Environment(AppModel.self) private var app
    @State private var conversation = Conversation()
    /// Plays the bang without a call (`-talkBang demo` and friends); nil in normal use.
    @State private var demo = TalkBangDemo(option: LaunchOptions.current.talkBang)

    var body: some View {
        NavigationStack {
            ZStack {
                LBColor.ink.ignoresSafeArea()
                VStack(spacing: 0) {
                    Spacer(minLength: 12)
                    character
                        .accessibilityHidden(true)
                    status
                        .padding(.top, 28)
                    Spacer(minLength: 12)
                    lines
                        .frame(height: 150, alignment: .top)
                    button
                        .padding(.bottom, 110)
                }
                .padding(.horizontal, DSSpacing.screenPadding)
            }
            .navigationTitle("Talk")
        }
        .onDisappear { conversation.stop() }
        .task { await demo?.run() }
    }

    /// The orb, or the glass bang behind `-talkBang`.
    @ViewBuilder private var character: some View {
        if let demo {
            TalkBang(mood: demo.mood, level: demo.level)
                .frame(width: 300, height: 330)
        } else if let flag = app.options.talkBang, flag != "0" {
            TalkBang(mood: mood(conversation.phase), level: conversation.level)
                .frame(width: 300, height: 330)
        } else {
            TalkOrb(level: conversation.level, live: conversation.isLive)
                .frame(width: 230, height: 230)
        }
    }

    private func mood(_ phase: Conversation.Phase) -> TalkBang.Mood {
        switch phase {
        case .listening: .listening
        case .speaking: .speaking
        default: .idle
        }
    }

    /// The phase the words describe: the demo's when it runs, so stills read true.
    private var phase: Conversation.Phase {
        switch demo?.mood {
        case .listening: .listening
        case .speaking: .speaking
        case .idle, nil: conversation.phase
        }
    }

    private var status: some View {
        VStack(spacing: 6) {
            Text(statusTitle)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(LBColor.text)
                .contentTransition(.opacity)
            Text(statusDetail)
                .font(LBFont.body)
                .foregroundStyle(LBColor.textMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 300)
        }
        .animation(LBMotion.press, value: phase)
    }

    @ViewBuilder private var lines: some View {
        if conversation.isLive || !conversation.agentLine.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                if !conversation.agentLine.isEmpty {
                    Text(conversation.agentLine)
                        .font(LBFont.japanese(19, weight: .semibold))
                        .foregroundStyle(LBColor.text)
                        .lineSpacing(4)
                }
                if !conversation.userLine.isEmpty {
                    Text("You: \(conversation.userLine)")
                        .font(LBFont.japanese(15, weight: .regular))
                        .foregroundStyle(LBColor.textMuted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .lineLimit(5)
            .transition(.opacity)
        } else {
            words
        }
    }

    /// The saved words Bang will try to use, so the learner knows what is coming.
    @ViewBuilder private var words: some View {
        let picked = practiceWords
        VStack(spacing: 10) {
            Text(picked.isEmpty ? "Save words in Watch and Bang will use them." : "Bang will use")
                .font(LBFont.caption)
                .foregroundStyle(LBColor.textMuted)
            if !picked.isEmpty {
                FlowLayout(spacing: 8) {
                    ForEach(picked, id: \.id) { word in
                        Text(word.written)
                            .font(LBFont.japanese(15, weight: .medium))
                            .foregroundStyle(LBColor.text)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(LBColor.card, in: Capsule())
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var button: some View {
        Button {
            Haptics.tap()
            if conversation.isLive {
                conversation.stop()
            } else {
                Task { await begin() }
            }
        } label: {
            Text(conversation.isLive ? "End" : "Start talking")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(conversation.isLive ? LBColor.text : LBColor.onPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(conversation.isLive ? LBColor.card : LBColor.primary, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("talk-button")
    }

    private var statusTitle: String {
        switch phase {
        case .idle: "Say it out loud"
        case .connecting: "Calling Bang"
        case .listening: "Your turn"
        case .speaking: "Bang is talking"
        case .failed: "That didn't connect"
        }
    }

    private var statusDetail: String {
        switch phase {
        case .idle: "Bang asks short questions with the words you saved. Answer in Japanese, or in English if you get stuck."
        case .connecting: "One moment."
        case .listening: "Answer in Japanese. Talk over Bang any time."
        case .speaking: "Listen for your words."
        case .failed(let reason): reason
        }
    }

    private var practiceWords: [Word] {
        app.saved.prefix(6).compactMap { app.library.words[$0.wordID] }
    }

    private func begin() async {
        let words = practiceWords
            .map { "\($0.written) (\($0.meanings.first ?? ""))" }
            .joined(separator: ", ")
        await conversation.start(
            level: app.level.title,
            savedWords: words.isEmpty ? "none yet, use everyday food words" : words,
            firstLine: "今日は何を食べた？")
    }
}

/// A glowing red sphere. Still at rest; while live it breathes slowly and swells with `level`.
/// Reduce Motion keeps it still and lets only the glow follow the voice.
private struct TalkOrb: View {
    let level: Double
    let live: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if live && !reduceMotion {
            TimelineView(.animation) { context in
                sphere(time: context.date.timeIntervalSinceReferenceDate)
            }
        } else {
            sphere(time: 0)
        }
    }

    private func sphere(time: Double) -> some View {
        let breath = live && !reduceMotion ? sin(time * 1.6) * 0.02 : 0
        let swell = reduceMotion ? 0 : level * 0.14
        let glow = live ? 0.35 + level * 0.55 : 0.18
        return ZStack {
            Circle()
                .fill(LBColor.accent)
                .blur(radius: 46)
                .opacity(glow)
                .scaleEffect(1.05 + level * 0.25)
            Circle()
                .fill(RadialGradient(
                    colors: [Color(red: 1.0, green: 0.30, blue: 0.28), LBColor.accent, LBColor.oxblood],
                    center: UnitPoint(x: 0.5 + sin(time * 0.7) * 0.05, y: 0.46 + cos(time * 0.5) * 0.05),
                    startRadius: 2, endRadius: 125))
                .blur(radius: 2)
            // A soft inner light, not a specular dot: it should read as a glow, not a ball.
            Circle()
                .fill(RadialGradient(colors: [Color(red: 1.0, green: 0.55, blue: 0.5).opacity(0.45), .clear],
                                     center: .center, startRadius: 0, endRadius: 90))
                .blur(radius: 12)
                .blendMode(.screen)
        }
        .scaleEffect(1 + breath + swell)
        .animation(.easeOut(duration: 0.1), value: level)
        .opacity(live ? 1 : 0.82)
        .animation(LBMotion.arrive, value: live)
    }
}
