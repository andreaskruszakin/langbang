import SwiftUI

/// Your words: every word the learner has met, as a three-column grid of small cards, newest
/// first, with filters by level. Talk and Settings open from its header. A tap on a card opens the
/// dictionary on the clip the word came from. Opened from the words seen pill over the feed.
struct YourWordsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var path: [Destination] = LaunchOptions.current.startPath
    @State private var filter: Filter = .all
    @State private var selection: DictionarySelection?
    @State private var player: ClipPlayer?
    /// The clip `player` holds, so a second word from the same clip reuses it.
    @State private var playerClipID: String?

    enum Destination: Hashable { case talk, settings }

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", new = "New", learning = "Learning", top = "Top level"
        var id: String { rawValue }

        func holds(_ level: Int) -> Bool {
            switch self {
            case .all: true
            case .new: level == 1
            case .learning: level > 1 && level < StudyRules.topLevel
            case .top: level >= StudyRules.topLevel
            }
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            let collection = app.collection
            let shown = collection.filter { filter.holds($0.level) }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    Text("Your words")
                        .font(.system(size: 32, weight: .bold))
                        .padding(.top, 18)
                    Text(subtitle(collection))
                        .font(.system(size: 15))
                        .foregroundStyle(LBColor.paperMuted)
                        .padding(.top, 2)
                        .accessibilityIdentifier("words-count")
                    if collection.isEmpty {
                        empty
                    } else {
                        filters
                        if shown.isEmpty {
                            Text("No words here yet.")
                                .foregroundStyle(LBColor.paperMuted)
                                .padding(.top, 24)
                        } else {
                            grid(shown)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .foregroundStyle(LBColor.paperInk)
            .background(LBColor.paper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .talk:
                    TalkView().tint(.white)
                case .settings:
                    SettingsView().tint(.white)
                }
            }
        }
        .sheet(item: $selection, onDismiss: { player?.pause() }) { selection in
            DictionarySheet(selection: selection) { token in hear(token, in: selection.clip) }
        }
        .accessibilityIdentifier("your-words")
    }

    private var header: some View {
        HStack {
            HeaderButton(label: "Back to the feed", id: "close-words") { dismiss() } content: {
                Image(systemName: "chevron.down").font(.system(size: 15, weight: .semibold))
            }
            Spacer()
            HStack(spacing: 6) {
                HeaderButton(label: "Talk", id: "open-talk") { path.append(.talk) } content: {
                    LBIcon.talk.image(20)
                }
                HeaderButton(label: "Settings", id: "open-settings") { path.append(.settings) } content: {
                    LBIcon.settings.image(20)
                }
            }
        }
        .padding(.top, 8)
    }

    private var filters: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(Filter.allCases) { option in
                    Button {
                        withAnimation(LBMotion.press) { filter = option }
                    } label: {
                        Text(option.rawValue)
                            .font(.system(size: 14, weight: option == filter ? .semibold : .medium))
                            .foregroundStyle(option == filter ? LBColor.paper : LBColor.paperInk)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(option == filter ? LBColor.paperInk : LBColor.paperFill,
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityAddTraits(option == filter ? .isSelected : [])
                    .accessibilityIdentifier("filter-\(option.rawValue)")
                }
            }
        }
        .scrollIndicators(.hidden)
        .padding(.top, 16)
    }

    private func grid(_ words: [CollectedWord]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(words) { entry in
                Button { open(entry) } label: {
                    MiniWordCard(word: entry.word, level: entry.level, clipID: entry.clipID,
                                 isNew: entry.level == 1, ground: .white)
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("word-\(entry.word.id)")
            }
        }
        .padding(.top, 16)
    }

    /// Nothing met yet: one line on how words get here and one way back to the clips.
    private var empty: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Every word you meet in a clip lands here, as a card.")
                .font(.system(size: 17))
            Button { dismiss() } label: {
                Text("Watch a clip")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(LBColor.paper)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(LBColor.paperInk, in: Capsule())
            }
            .buttonStyle(PressStyle())
            .accessibilityIdentifier("watch-a-clip")
        }
        .padding(.top, 28)
    }

    private func subtitle(_ collection: [CollectedWord]) -> String {
        let top = collection.filter { $0.level >= StudyRules.topLevel }.count
        switch (collection.count, top) {
        case (0, _): return "None collected yet"
        case (_, 0): return "\(collection.count) collected, none at the top level yet"
        default: return "\(collection.count) collected, \(top) at the top level"
        }
    }

    private func open(_ entry: CollectedWord) {
        guard let clip = entry.clipID.flatMap({ app.library.clip($0) }),
              let index = clip.tokenIndex(of: entry.word.id) else { return }
        Haptics.tap()
        selection = DictionarySelection(pageID: "words", clip: clip, tokenIndex: index)
    }

    /// Plays one token from the word's clip, loading that clip the first time.
    private func hear(_ token: Token, in clip: Clip) {
        if playerClipID != clip.id {
            player?.pause()
            player = app.library.videoURL(for: clip).map { ClipPlayer(url: $0, muted: false) }
            playerClipID = clip.id
        }
        player?.playSnippet(from: token.start - 0.15, to: token.end + 0.2)
    }
}

/// A 38pt square button on a gray fill, for the header.
private struct HeaderButton<Content: View>: View {
    let label: String
    let id: String
    let action: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        Button(action: action) {
            content()
                .foregroundStyle(LBColor.paperInk)
                .frame(width: 38, height: 38)
                .background(LBColor.paperFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}

private extension LaunchOptions {
    /// `-talk` and `-settings` open Your words with that screen already pushed.
    var startPath: [YourWordsView.Destination] {
        openTalk ? [.talk] : openSettings ? [.settings] : []
    }
}
