import SwiftUI

/// Talk, the third tab: say the words you are learning out loud to Bang, a voice agent, and hear
/// them back in use.
/// Bang himself carries the screen, the icon's two glass bangs (`TalkBang`). There is no title: the
/// character is the heading. Once a call starts, the help text and the word chips step away and
/// the call reads back as a transcript under Bang: his lines on paper at the left, the learner's at
/// the right, newest at the bottom, every line whole.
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
                    .frame(maxHeight: isLive ? 12 : .infinity)
                character
                    .frame(width: isLive ? 220 : 300, height: isLive ? 242 : 330)
                    .accessibilityElement()
                    .accessibilityLabel(statusTitle)
                    .accessibilityIdentifier("talk-status")
                if isLive {
                    transcript
                        .padding(.top, 8)
                        .transition(.opacity)
                } else {
                    status
                        .padding(.top, 28)
                    Spacer(minLength: 12)
                    words
                        .frame(height: 150, alignment: .top)
                }
                button
                    .padding(.top, isLive ? 12 : 0)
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

    /// The call so far, scrolled to its newest line. Before Bang's first words his bubble holds three
    /// dots. The top edge fades, so older lines slide away under Bang.
    private var transcript: some View {
        let lines = demo == nil ? conversation.lines : Self.demoLines
        let newestBang = lines.last(where: \.fromBang)?.id
        return ScrollView {
            LazyVStack(spacing: 10) {
                if lines.isEmpty {
                    TalkLine(text: "…", fromBang: true, id: "talk-bubble")
                }
                ForEach(lines) { line in
                    TalkLine(text: line.text, fromBang: line.fromBang,
                             id: line.fromBang ? (line.id == newestBang ? "talk-bubble" : "talk-bang-line") : "talk-you")
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.vertical, 16)
            .animation(LBMotion.arrive, value: lines)
        }
        // Opens at the newest line and stays there as lines arrive.
        .defaultScrollAnchor(.bottom)
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .scrollIndicators(.hidden)
        .mask {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.06)],
                           startPoint: .top, endPoint: .bottom)
        }
        .accessibilityIdentifier("talk-transcript")
    }

    /// The call's real first line, so a demo still reads the way a call starts.
    private static let demoLine = "今日は何を食べた？"

    /// A short call for stills and recordings: Bang's opener, an answer and a reply long enough to
    /// wrap.
    private static let demoLines: [Conversation.Line] = [
        .init(id: 0, fromBang: true, text: "やあ！今日は何を食べた？"),
        .init(id: 1, fromBang: false, text: "ラーメンを食べました。とても美味しかったです。"),
        .init(id: 2, fromBang: true, text: "ラーメン、いいね！どんなラーメン？味噌、醤油、それとも豚骨？\nRamen, nice! What kind? Miso, soy sauce or tonkotsu?"),
    ]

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

/// One line of the call. Bang's sit on paper at the left, the learner's on the card colour at the
/// right; both wrap to as many lines as they need.
private struct TalkLine: View {
    let text: String
    let fromBang: Bool
    let id: String

    var body: some View {
        HStack(spacing: 0) {
            if !fromBang { Spacer(minLength: 48) }
            Text(text)
                .font(LBFont.japanese(fromBang ? 19 : 17, weight: fromBang ? .semibold : .regular))
                .foregroundStyle(fromBang ? LBColor.paperInk : LBColor.text)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(fromBang ? LBColor.paperCard : LBColor.card,
                            in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .accessibilityLabel(fromBang ? text : "You: \(text)")
                .accessibilityIdentifier(id)
            if fromBang { Spacer(minLength: 48) }
        }
    }
}
