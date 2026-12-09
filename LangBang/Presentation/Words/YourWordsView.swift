import SwiftUI

/// Your words: the collection (CARDS.md, "What moves", Your words). Every card met, newest first, in
/// rows of three, then under All every word not met yet face down in gray. Chips filter by status.
/// The grid deals itself in 45ms apart. A tap deals that card up large over a blur of the grid, where
/// it sways and turns like any large card; "Open the dictionary" opens it on the clip the word came
/// from, and a tap outside puts it back. Settings opens from the header. It is the Words tab, which
/// the words seen pill over the feed also opens.
struct YourWordsView: View {
    @Bindable var app: AppModel
    @Environment(\.cardsStill) private var still
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var path: [Destination] = LaunchOptions.current.startPath
    @State private var filter: Filter = .all
    @State private var opened: CollectedWord?
    @State private var dealt = false
    @State private var gridWidth: CGFloat = 0
    @State private var selection: DictionarySelection?
    @State private var player: ClipPlayer?
    /// The clip `player` holds, so a second word from the same clip reuses it.
    @State private var playerClipID: String?

    enum Destination: Hashable { case settings }

    enum Filter: Hashable, Identifiable {
        case all
        case status(CardStatus)
        static let allCases: [Filter] = [.all] + CardStatus.allCases.map(Filter.status)
        var id: String { title }
        var title: String {
            switch self {
            case .all: "All"
            case .status(let status): status.title
            }
        }

        func holds(_ status: CardStatus) -> Bool {
            switch self {
            case .all: true
            case .status(let wanted): status == wanted
            }
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            let collection = app.collection
            let shown = collection.filter { filter.holds($0.status) }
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
                            Text("No \(filter.title) cards yet.")
                                .foregroundStyle(LBColor.paperMuted)
                                .padding(.top, 24)
                        } else {
                            grid(shown, unmet: filter == .all ? max(0, app.collectible.count - collection.count) : 0)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .foregroundStyle(LBColor.paperInk)
            .paperBlur(opened != nil, reduceTransparency: reduceTransparency)
            .overlay { if let opened { openCard(opened) } }
            .background(LBColor.paper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .settings:
                    SettingsView().tint(.white)
                }
            }
        }
        // The bar sits over paper here, so it takes the light look.
        .toolbarColorScheme(.light, for: .tabBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("your-words")
        .onAppear { withAnimation { dealt = true } }
        .sheet(item: $selection, onDismiss: { player?.pause() }) { selection in
            DictionarySheet(selection: selection) { token in hear(token, in: selection.clip) }
        }
    }

    private var header: some View {
        HStack {
            Spacer()
            HeaderButton(label: "Settings", id: "open-settings") { path.append(.settings) } content: {
                LBIcon.settings.image(20)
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
                        Text(option.title)
                            .font(.system(size: 14, weight: option == filter ? .semibold : .medium))
                            .foregroundStyle(option == filter ? LBColor.paper : LBColor.paperInk)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(option == filter ? LBColor.paperInk : LBColor.paperFill,
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityAddTraits(option == filter ? .isSelected : [])
                    .accessibilityIdentifier("filter-\(option.title)")
                }
            }
        }
        .scrollIndicators(.hidden)
        .padding(.top, 16)
    }

    /// The cards in rows of three, scaled to the width so three fit on the smallest iPhone, then the
    /// words not met yet face down. Each deals in 45ms after the one before; past the first screen
    /// they are simply there.
    private func grid(_ words: [CollectedWord], unmet: Int) -> some View {
        let gap = LBCard.gridColumnGap
        let small = LBCard.Size.small
        let scale = gridWidth > 0 ? (gridWidth - gap * 2) / 3 / small.width : 1
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap), count: 3),
                         spacing: LBCard.gridRowGap) {
            ForEach(Array(words.enumerated()), id: \.element.id) { index, entry in
                Button { open(entry) } label: {
                    if let content = app.card(for: entry.word.id) {
                        WordCardFace(content: content, size: .small)
                            .fitted(scale)
                    }
                }
                .buttonStyle(PressStyle())
                .dealt(dealt, index: index, still: still)
                .accessibilityIdentifier("word-\(entry.word.id)")
            }
            ForEach(0..<unmet, id: \.self) { index in
                UnmetCard()
                    .fitted(scale)
                    .dealt(dealt, index: words.count + index, still: still)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { gridWidth = $0 }
        .padding(.top, 16)
    }

    /// A card dealt up large over the blurred grid: it rises, sways and turns on a tap. "Open the
    /// dictionary" goes to the word in its clip; a tap anywhere else puts it back.
    private func openCard(_ entry: CollectedWord) -> some View {
        ZStack {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { close() }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Close")
                .accessibilityIdentifier("close-card")
            VStack(spacing: 0) {
                if let content = app.card(for: entry.word.id) {
                    StageCard(content: content, arrival: .rise, fresh: false)
                        .padding(.top, LBCard.stageTop)
                }
                Spacer(minLength: 0)
                Button("Open the dictionary") { openDictionary(entry) }
                    .buttonStyle(CardButtonStyle(dark: true))
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                    .accessibilityIdentifier("open-dictionary")
            }
        }
        .transition(.opacity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("opened-card")
    }

    /// Nothing met yet: one line on how words get here and one way back to the clips.
    private var empty: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Every word you meet in a clip lands here, as a card.")
                .font(.system(size: 17))
            Button { app.tab = .watch } label: {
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

    /// "12 of 207 collected. 2 Legendary."
    private func subtitle(_ collection: [CollectedWord]) -> String {
        let legendary = collection.filter { $0.status == .legendary }.count
        let collected = "\(collection.count) of \(app.collectible.count) collected."
        return legendary == 0 ? collected : "\(collected) \(legendary) Legendary."
    }

    private func open(_ entry: CollectedWord) {
        withAnimation(still ? .easeOut(duration: 0.2) : LBMotion.backdrop) { opened = entry }
    }

    private func close() {
        CardHaptic.tick.play()
        withAnimation(still ? .easeOut(duration: 0.2) : LBMotion.backdrop) { opened = nil }
    }

    private func openDictionary(_ entry: CollectedWord) {
        guard let clip = entry.clipID.flatMap({ app.library.clip($0) }),
              let index = clip.tokenIndex(of: entry.word.id) else { return }
        Haptics.tap()
        opened = nil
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

private extension View {
    /// Deals a grid card in: up from below and turned a little, 45ms after the one before. Cards past
    /// the first screen come in with no wait.
    func dealt(_ dealt: Bool, index: Int, still: Bool) -> some View {
        opacity(dealt ? 1 : 0)
            .offset(y: dealt || still ? 0 : 24)
            .rotationEffect(.degrees(dealt || still ? 0 : -4))
            .animation(still ? .easeOut(duration: 0.2)
                       : LBMotion.cardArrive.delay(Double(min(index, 18)) * LBCard.Time.gridGap), value: dealt)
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
    /// `-settings` opens Your words with Settings already pushed.
    var startPath: [YourWordsView.Destination] {
        openSettings ? [.settings] : []
    }
}
