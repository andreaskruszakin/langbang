import SwiftUI

/// Talk, the third tab: say the words you are learning out loud to Bang, a voice agent, and hear
/// them back in use.
/// Bang himself carries the screen, the icon's two glass bangs (`TalkBang`). There is no title: the
/// character is the heading. Once a call starts, Bang comes closer, the help text and the word
/// chips step away, and what Bang says shows in a speech bubble under him.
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
                    .frame(width: isLive ? 360 : 300, height: isLive ? 396 : 330)
                    .offset(y: isLive ? 26 : 0)
                    .accessibilityElement()
                    .accessibilityLabel(statusTitle)
                    .accessibilityIdentifier("talk-status")
                ZStack(alignment: .top) {
                    status
                        .opacity(isLive ? 0 : 1)
                    if isLive {
                        bubble
                            .transition(.scale(scale: 0.8, anchor: .top).combined(with: .opacity))
                    }
                }
                .padding(.top, isLive ? 40 : 28)
                Spacer(minLength: 12)
                words
                    .frame(height: 150, alignment: .top)
                    .opacity(isLive ? 0 : 1)
                button
                    .padding(.bottom, 24)
            }
            .padding(.horizontal, DSSpacing.screenPadding)
            .animation(LBMotion.arrive, value: isLive)
        }
        .onDisappear { conversation.stop() }
        .task { await demo?.run() }
    }

    private var character: some View {
        TalkCharacter(conversation: conversation, demo: demo)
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

    /// A call is on, or the demo plays one: Bang comes closer and talks in the bubble.
    private var isLive: Bool { conversation.isLive || (demo.map { $0.mood != .idle } ?? false) }

    /// What Bang just said, on paper with a tail up to him, and the learner's last line under it.
    /// Before Bang's first words it holds three dots.
    private var bubble: some View {
        let said = demo == nil ? conversation.agentLine : Self.demoLine
        return VStack(spacing: 10) {
            Text(said.isEmpty ? "…" : said)
                .font(LBFont.japanese(20, weight: .semibold))
                .foregroundStyle(LBColor.paperInk)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .lineLimit(4)
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .background(LBColor.paperCard, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(alignment: .top) {
                    BubbleTail()
                        .fill(LBColor.paperCard)
                        .frame(width: 22, height: 10)
                        .offset(y: -9)
                }
                .contentTransition(.opacity)
                .animation(LBMotion.press, value: said)
                .accessibilityIdentifier("talk-bubble")
            if demo == nil, !conversation.userLine.isEmpty {
                Text("You: \(conversation.userLine)")
                    .font(LBFont.japanese(15, weight: .regular))
                    .foregroundStyle(LBColor.textMuted)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: 320)
    }

    /// The call's real first line, so a demo still reads the way a call starts.
    private static let demoLine = "今日は何を食べた？"

    /// The words Bang will try to use, so the learner knows what is coming.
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
        case .idle: "Bang asks short questions with the words you are learning. Answer in Japanese, or in English if you get stuck."
        case .connecting: "One moment."
        case .listening: "Answer in Japanese. Talk over Bang any time."
        case .speaking: "Listen for your words."
        case .failed(let reason): reason
        }
    }

    private var practiceWords: [Word] {
        app.collection.filter { $0.level < StudyRules.topLevel }.prefix(6).map(\.word)
    }

    private func begin() async {
        let words = practiceWords
            .map { "\($0.written) (\($0.meanings.first ?? ""))" }
            .joined(separator: ", ")
        await conversation.start(
            level: app.level.title,
            savedWords: words.isEmpty ? "none yet, use everyday food words" : words,
            firstLine: Self.demoLine)
    }
}

/// Bang, following the call, or the demo when one runs. Its own view, so the mic level, which
/// changes with every chunk the mic hands over, redraws Bang and not the whole screen.
private struct TalkCharacter: View {
    let conversation: Conversation
    let demo: TalkBangDemo?

    var body: some View {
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
}

/// The bubble's tail: a small rounded triangle pointing up at Bang.
private struct BubbleTail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.minY - rect.height))
        path.closeSubpath()
        return path
    }
}
