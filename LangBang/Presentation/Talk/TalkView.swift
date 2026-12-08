import SwiftUI

/// The third tab: say your saved words out loud to Bang, a voice agent, and hear them back in use.
/// Bang himself carries the screen, the icon's two glass bangs (`TalkBang`). There is no title: the
/// tab bar already says where you are, and the character is the heading.
struct TalkView: View {
    @Environment(AppModel.self) private var app
    @State private var conversation = Conversation()
    /// Plays the bang without a call (`-talkBang demo` and friends); nil in normal use.
    @State private var demo = TalkBangDemo(option: LaunchOptions.current.talkBang)

    var body: some View {
        ZStack {
            LBColor.ink.ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer(minLength: 12)
                character
                    .frame(width: 300, height: 330)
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
        .onDisappear { conversation.stop() }
        .task { await demo?.run() }
    }

    /// Bang, following the call, or the demo when one runs.
    @ViewBuilder private var character: some View {
        if let demo {
            TalkBang(mood: demo.mood, level: demo.level, voice: demo.heardNow)
        } else {
            TalkBang(mood: mood(conversation.phase), level: conversation.level, voice: conversation.heardNow)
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
