import AVFoundation
import Foundation
import Observation

/// How the subtitle line shows. Cycled from the rail.
enum SubtitleMode: String, CaseIterable {
    case japanese, both, off

    var railLabel: String {
        switch self {
        case .japanese: "JP"
        case .both: "JP+EN"
        case .off: "Off"
        }
    }

    var next: SubtitleMode {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
}

/// The word card's subject: one token in one clip.
struct CardSelection: Identifiable, Hashable {
    let itemID: String
    let clip: Clip
    let tokenIndex: Int
    var id: String { "\(itemID)#\(tokenIndex)" }
    var token: Token { clip.tokens[tokenIndex] }
}

/// What a token shows in the subtitle line.
enum TokenMark { case plain, newWord, returning }

/// Owns the feed: which clips play in which order, which one is active, its player, the
/// subtitle mode, the open card, and the return moment (through the placeholder `ReturnRule`).
@Observable
final class FeedViewModel {
    struct Item: Identifiable, Hashable {
        let id: String
        let clip: Clip
    }

    private(set) var items: [Item] = []
    var activeID: String?
    var subtitleMode: SubtitleMode = .japanese
    var card: CardSelection? {
        didSet { if let card { lastCard = card } }
    }
    /// The feed tab is on screen. Off-screen, nothing plays.
    var isVisible = true { didSet { syncPlayback() } }

    private let app: AppModel
    @ObservationIgnored private var players: [String: ClipPlayer] = [:]
    @ObservationIgnored private var tappedReturning: Set<String> = []
    @ObservationIgnored private var round = 0
    /// The feed item last reported as viewed. The scroll position re-reports the same item when a
    /// card closes or the view settles, and one visit must count once toward today's clips.
    @ObservationIgnored private var lastViewed: String?
    @ObservationIgnored private var didApplyLaunchOptions = false
    @ObservationIgnored private var lastCard: CardSelection?
    /// `-freezeAt` holds the first frame still until the learner scrolls.
    @ObservationIgnored private var holdingFrame = false

    init(app: AppModel) {
        self.app = app
        subtitleMode = app.subtitleDefault
        rebuild()
    }

    var activeIndex: Int? { items.firstIndex { $0.id == activeID } }
    var activeClip: Clip? { activeIndex.map { items[$0].clip } }

    /// Rebuilds the queue for the current topics and starts at the top.
    func rebuild() {
        players.values.forEach { $0.pause() }
        players = [:]
        round = 0
        items = makeRound()
        activeID = items.first?.id
        activate(activeID)
    }

    func player(for item: Item) -> ClipPlayer? {
        if let player = players[item.id] { return player }
        guard isNear(item.id), let url = app.library.videoURL(for: item.clip) else { return nil }
        let player = ClipPlayer(url: url, muted: app.options.muted)
        players[item.id] = player
        return player
    }

    // MARK: Scrolling

    func activeChanged(from oldID: String?, to newID: String?) {
        guard oldID != newID else { return }
        if let oldID, let old = items.first(where: { $0.id == oldID }) {
            settleReturns(in: old.clip)
            players[oldID]?.pause()
        }
        activate(newID)
    }

    private func activate(_ id: String?) {
        tappedReturning = []
        if didApplyLaunchOptions { holdingFrame = false }
        guard let id, let index = items.firstIndex(where: { $0.id == id }) else { return }
        let clip = items[index].clip
        if lastViewed != id {
            lastViewed = id
            app.events.log(.clipView(clip: clip.id))
        }
        if index >= items.count - 3 { items += makeRound() }
        players = players.filter { isNear($0.key) }
        guard let player = player(for: items[index]) else { return }
        if !didApplyLaunchOptions {
            didApplyLaunchOptions = true
            if let freeze = app.options.freezeAt {
                holdingFrame = true
                player.freeze(at: freeze)
            } else if isVisible {
                player.restart(slow: app.slowByDefault)
            }
            if app.options.openCard, let token = clip.tokenIndex(of: clip.newWord) {
                open(tokenIndex: token, in: items[index])
            }
            return
        }
        if isVisible { player.restart(slow: app.slowByDefault) }
    }

    private func syncPlayback() {
        guard !holdingFrame, let activeID, let player = players[activeID] else { return }
        if isVisible, card == nil { player.play() } else { player.pause() }
    }

    // MARK: Tokens and the card

    func mark(for token: Token, in clip: Clip) -> TokenMark {
        guard let word = token.word else { return .plain }
        if ReturnRule.returning(in: clip, saved: app.saved).contains(where: { $0.wordID == word }) { return .returning }
        if word == clip.newWord, !app.isKnown(word), app.savedWord(word) == nil { return .newWord }
        return .plain
    }

    /// Readings show over every word, except for learners who get by, who keep them for
    /// less common words and the words being learned.
    /// The few English words shown under a word while English is on: the word's own label,
    /// else its meaning in this sentence, cut to its first sense. Particles and names get none.
    func gloss(for token: Token) -> String? {
        guard let word = token.word.flatMap({ app.library.words[$0] }) else { return nil }
        if let gloss = word.gloss { return gloss }
        let skipped = ["particle", "copula", "auxiliary", "interjection", "name"]
        guard !skipped.contains(where: word.pos.contains) else { return nil }
        let meaning = token.meaningHere ?? word.meanings.first ?? ""
        let first = meaning.split(separator: "(").first?.split(separator: ",").first ?? ""
        let short = first.trimmingCharacters(in: .whitespaces)
        return short.isEmpty || short.count > 16 ? nil : short
    }

    func showsReading(_ token: Token, mark: TokenMark) -> Bool {
        guard app.level == .getBy, mark == .plain, let word = token.word.flatMap({ app.library.words[$0] }) else { return true }
        return word.band.rawValue >= FrequencyBand.top5k.rawValue
    }

    func returningWords(in clip: Clip) -> [SavedWord] { ReturnRule.returning(in: clip, saved: app.saved) }

    func open(tokenIndex: Int, in item: Item) {
        guard let word = item.clip.tokens[tokenIndex].word else { return }
        Haptics.tap()
        players[item.id]?.pause()
        app.events.log(.tokenTap(clip: item.clip.id, word: word))
        app.events.log(.cardOpen(clip: item.clip.id, word: word))
        if returningWords(in: item.clip).contains(where: { $0.wordID == word }), !tappedReturning.contains(word) {
            tappedReturning.insert(word)
            app.returnTapped(word, in: item.clip.id)
        }
        card = CardSelection(itemID: item.id, clip: item.clip, tokenIndex: tokenIndex)
    }

    /// The card closed: the clip picks up from the start of its sentence.
    func cardDismissed() {
        guard isVisible, let selection = lastCard, selection.itemID == activeID else { return }
        players[selection.itemID]?.restart()
    }

    func save(_ selection: CardSelection) {
        guard let word = selection.token.word else { return }
        app.save(word, from: selection.clip.id)
        if let index = items.firstIndex(where: { $0.id == selection.itemID }) {
            ReturnRule.pullForward(&items, wordID: word, after: index, clip: \.clip)
        }
    }

    func markKnown(_ selection: CardSelection) {
        guard let word = selection.token.word else { return }
        app.markKnown(word, in: selection.clip.id)
    }

    func playSnippet(_ selection: CardSelection) {
        let token = selection.token
        players[selection.itemID]?.playSnippet(from: token.start - 0.15, to: token.end + 0.2)
    }

    func playSentence(_ selection: CardSelection) {
        players[selection.itemID]?.playSnippet(from: 0, to: selection.clip.duration)
    }

    // MARK: Rail

    func replay(_ item: Item) {
        app.events.log(.replay(clip: item.clip.id))
        players[item.id]?.restart()
    }

    func slow(_ item: Item) {
        app.events.log(.slow(clip: item.clip.id))
        players[item.id]?.restart(slow: true)
    }

    func cycleSubtitles() {
        subtitleMode = subtitleMode.next
        app.events.log(.subtitleMode(subtitleMode.rawValue))
    }

    func toggleSentence(_ item: Item) { app.toggleSentence(item.clip.id) }
    func logShare(_ item: Item) { app.events.log(.share(clip: item.clip.id)) }

    func shareText(_ clip: Clip) -> String {
        "\(clip.plainSentence)\n\(clip.english)\n\nCaught on LangBang"
    }

    // MARK: Helpers

    /// Words that came back in `clip` and passed without a tap are caught. Placeholder rule.
    private func settleReturns(in clip: Clip) {
        for saved in returningWords(in: clip) where !tappedReturning.contains(saved.wordID) {
            app.returnRecognised(saved.wordID, in: clip.id)
        }
    }

    private func isNear(_ id: String) -> Bool {
        guard let active = activeIndex, let index = items.firstIndex(where: { $0.id == id }) else { return false }
        return abs(active - index) <= 1
    }

    private func makeRound() -> [Item] {
        defer { round += 1 }
        return FeedOrder.clips(for: app.topics, in: app.library).map { Item(id: "\(round)-\($0.id)", clip: $0) }
    }
}
