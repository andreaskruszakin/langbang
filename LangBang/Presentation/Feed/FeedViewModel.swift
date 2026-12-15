import AVFoundation
import Foundation
import Observation

/// The dictionary's subject: one token in one clip.
struct DictionarySelection: Identifiable, Hashable {
    let pageID: String
    let clip: Clip
    let tokenIndex: Int
    var id: String { "\(pageID)#\(tokenIndex)" }
}

/// What the mark under a word shows: the round's new word gets the red bar, a word being learned
/// its level as pips, a known word nothing.
enum TokenMark: Equatable { case none, newWord, learning(Int) }

/// Owns the feed as a run of study rounds (PLAN.md, "One round"): the pages in order, which one
/// is on screen, its player, the new-word cards, the tests and the round end. The rules come from
/// `RoundPlanner`; what the learner did goes to `AppModel`.
@Observable
final class FeedViewModel {
    /// One page of the vertical feed. Cards, tests and the round end sit over a clip page or on
    /// their own page, so the feed stays one swipe per thing.
    struct Page: Identifiable, Hashable {
        enum Kind: Hashable {
            case clip(Clip)
            case tests
            case roundEnd
        }
        let id: String
        let kind: Kind

        var clip: Clip? { if case .clip(let clip) = kind { clip } else { nil } }
    }

    /// The round in play.
    struct Round {
        let number: Int
        let plan: RoundPlan
        let reviewWords: [String]
        let bridge: (clip: Clip, word: String)?
        /// The page the opening clip plays on, where the cards show.
        let openingPageID: String?
        /// New words whose card has not shown yet. The first one is on screen.
        var cardsLeft: [String]
        /// Clips that counted this round, in the order they did.
        var counted: [Clip] = []
        /// Clips swiped away too soon and already put back once.
        var requeued: Set<String> = []
        var tests: [TestQuestion] = []
        var testIndex = 0
        /// The test's clip has played through once, so its question and answers are up.
        var asking = false
        /// The answer picked for the test on screen, and how its word moved.
        var picked: Int?
        var change: LevelChange?
        var right = 0
        var missed: [String] = []
        /// Cards that moved up a status in the tests, for the round end's hand and its showcase.
        var movedUp: [LevelChange] = []
    }

    private(set) var pages: [Page] = []
    var activeID: String?
    private(set) var round: Round?
    var subtitleMode: SubtitleMode = .japanese
    /// The tools hold the current frame without changing the learner's own pause.
    var toolsOpen = false {
        didSet { if oldValue != toolsOpen { syncPlayback() } }
    }
    // Both lookup depths hold the player. Going deeper never releases the pause.
    private enum Lookup {
        case preview(DictionarySelection)
        case entry(DictionarySelection)
    }
    private var lookup: Lookup? {
        didSet { syncPlayback() }
    }
    var preview: DictionarySelection? {
        switch lookup {
        case .preview(let selection), .entry(let selection): selection
        case nil: nil
        }
    }
    var dictionaryExpanded: Bool {
        get {
            if case .entry = lookup { return true }
            return false
        }
        set {
            guard let preview else { return }
            lookup = newValue ? .entry(preview) : .preview(preview)
        }
    }
    /// Holding the frosted picture must also hold the audio, credit and hands-free advance.
    var holdingDeck = false {
        didSet { syncPlayback() }
    }
    /// The front page stays mounted until its last frame has cleared the deck.
    private(set) var leavingID: String?
    private(set) var returningID: String?
    /// Keep the scheduled place in the round while the learner revisits earlier clips.
    private var resumeID: String?
    /// A short line over the feed ("Too fast. That one didn't count."), cleared by the view once it
    /// shows.
    var notice: Notice?

    struct Notice: Equatable {
        let title: String
        var detail: String?
        var seconds = 1.6
    }

    /// With hands-free on, each bang plays this many times before the next one comes, so a learner
    /// hears every line twice.
    static let handsFreePlays = 2
    /// The feed is on screen. Behind another tab or a sheet, nothing plays, and the page in front
    /// counts as viewed (and a card collects its word) only once the feed shows.
    var isVisible = true {
        didSet {
            guard isVisible, !oldValue else { return syncPlayback() }
            reportViewed()
            if let pending = pendingStart, pending == activeID, let page = activePage, let player = player(for: page) {
                pendingStart = nil
                start(page, player)
            } else {
                syncPlayback()
            }
        }
    }

    private let app: AppModel
    @ObservationIgnored private var players: [String: ClipPlayer] = [:]
    @ObservationIgnored private var rounds = 0
    @ObservationIgnored private var generator: SeededGenerator
    /// The page last reported as viewed. The scroll position re-reports the same page when a sheet
    /// closes or the view settles, and one visit must count once toward today's clips.
    @ObservationIgnored private var lastViewed: String?
    @ObservationIgnored private var didApplyLaunchOptions = false
    /// The page that was due to start while the feed was out of sight.
    @ObservationIgnored private var pendingStart: String?
    /// `-freezeAt` holds the first frame still until the learner scrolls.
    @ObservationIgnored private var holdingFrame = false
    /// `visible` is false when the app opens on another tab, so nothing counts until Watch shows.
    init(app: AppModel, visible: Bool = true) {
        self.app = app
        isVisible = visible
        generator = SeededGenerator(seed: app.options.seed ?? UInt64(Date.now.timeIntervalSince1970))
        subtitleMode = app.subtitleDefault
        app.feed = self
        restart()
        applyJump()
    }

    var activeIndex: Int? { pages.firstIndex { $0.id == activeID } }
    var activePage: Page? { activeIndex.map { pages[$0] } }
    var previousClip: Page? {
        guard let index = activeIndex, index > 0, pages[index - 1].clip != nil else { return nil }
        return pages[index - 1]
    }

    private var studyIndex: Int? {
        guard let resumeID else { return activeIndex }
        return pages.firstIndex { $0.id == resumeID }
    }

    /// Use the live queue, including requeued clips. A check never previews its answer.
    var deck: ArraySlice<Page> {
        guard let index = activeIndex else { return [] }
        return pages[index...].prefix(LBFeed.behindCount + 1).prefix { $0.clip != nil }
    }

    /// The tab bar steps aside on the new-word card, the tests and the round end, and comes back
    /// with the next clip.
    var hidesTabBar: Bool {
        guard let page = activePage else { return false }
        return card != nil || page.clip == nil
    }

    /// The word whose new-word card is showing over the opening clip.
    var card: String? {
        guard let round, let id = round.openingPageID, activeID == id else { return nil }
        return round.cardsLeft.first
    }

    /// The test on screen, once the tests page is active.
    var test: TestQuestion? {
        guard let round, activePage?.kind == .tests, round.testIndex < round.tests.count else { return nil }
        return round.tests[round.testIndex]
    }

    /// Cards, tests and the round end hold the feed still until they are done.
    var locksScroll: Bool {
        toolsOpen || lookup != nil || leavingID != nil || returningID != nil || card != nil || activePage?.clip == nil
    }

    /// Starts the feed over for the current topics. The first time, nothing is on screen yet to
    /// report the change, so the first page starts here; after that the view's `onChange` starts it.
    func restart() {
        let first = pages.isEmpty
        leavingID = nil
        returningID = nil
        resumeID = nil
        players.values.forEach { $0.pause() }
        players = [:]
        pages = []
        toolsOpen = false
        lookup = nil
        round = nil
        startRound()
        activeID = pages.first?.id
        if first { activate(activeID) }
    }

    /// Plans the next round and appends its pages: the opening clip, the clips after it, and the
    /// tests page.
    private func startRound() {
        rounds += 1
        let review = app.state.reviewWords
        let ordered = app.library.clipOrder(for: app.topics)
        let planner = RoundPlanner(clips: ordered, words: app.library.words, levels: app.levelOf)
        let plan = RoundPlanner.plan(clips: ordered, words: app.library.words,
                                     levels: app.levelOf, watched: app.watched, reviewWords: review)
        let bridge = planner.bridge(in: plan.clips, newWords: plan.newWords, reviewWords: review)
        let clips = [plan.opening].compactMap { $0 } + plan.clips
        let added = clips.map { Page(id: "\(rounds)-\($0.id)", kind: .clip($0)) }
        round = Round(number: rounds, plan: plan, reviewWords: review, bridge: bridge,
                      openingPageID: plan.opening == nil ? nil : added.first?.id,
                      cardsLeft: plan.newWords)
        pages += added
        pages.append(Page(id: "\(rounds)-tests", kind: .tests))
    }

    func player(for page: Page) -> ClipPlayer? {
        if let player = players[page.id] { return player }
        guard let clip = page.clip ?? (page.kind == .tests ? test?.clip : nil), isNear(page.id),
              let url = app.library.videoURL(for: clip) else { return nil }
        let player = ClipPlayer(url: url, muted: app.options.muted)
        player.onFinish = { [weak self] in self?.clipFinished(page.id) }
        if let clip = page.clip {
            player.plays = Self.handsFreePlays
            player.onMark = { [weak self] in self?.count(clip, pageID: page.id) }
        }
        players[page.id] = player
        return player
    }

    // MARK: Scrolling

    func throwClip() {
        guard !locksScroll, activePage?.clip != nil, let activeID else { return }
        players[activeID]?.pause()
        leavingID = activeID
    }

    func completeThrow(_ id: String) {
        guard id == leavingID, id == activeID else { return }
        leavingID = nil
        advance()
    }

    func activeChanged(from oldID: String?, to newID: String?) {
        guard oldID != newID else { return }
        if let oldID, let old = pages.first(where: { $0.id == oldID }) {
            players[oldID]?.pause()
            if resumeID == nil, let clip = old.clip { leave(clip, pageID: oldID) }
        }
        if let resumeID, newID == resumeID { self.resumeID = nil }
        activate(newID)
    }

    /// Moves the feed to the next page, the way hands-free and the countdowns do. The view's
    /// `onChange` of `activeID` then runs `activeChanged`, as it does for a swipe.
    private func advance() {
        guard let index = activeIndex, index + 1 < pages.count else { return }
        CardHapticTrace.shared.mark("front:\(pages[index + 1].id)")
        activeID = pages[index + 1].id
    }

    /// A card pulled down brings back the clip before it, while there is one this round.
    func retreat() {
        guard let previousClip, let activeID, !locksScroll else { return }
        players[activeID]?.pause()
        returningID = previousClip.id
    }

    func completeRetreat(_ id: String) {
        guard returningID == id else { return }
        returningID = nil
        if resumeID == nil { resumeID = activeID }
        activeID = id
    }

    /// The count stays put while browsing clips behind the learner's place in the round.
    var clipsLeft: Int {
        guard let index = studyIndex else { return 0 }
        return pages[(index + 1)...].prefix { $0.clip != nil }.count
    }

    /// The round's new word, the one your card in hand belongs to.
    var handWord: String? { round?.plan.newWords.first }

    /// Match a single spoken line. Preloaded cards reserve the same space as the active clip.
    func comeback(in page: Page, line: ClipLine) -> [Int]? {
        guard resumeID == nil, let bridge = round?.bridge,
              page.clip?.id == bridge.clip.id, let handWord else { return nil }
        let tokens = bridge.clip.tokens
        let range = line.from..<min(line.to, tokens.count)
        guard let new = range.first(where: { tokens[$0].word == handWord }),
              let old = range.first(where: { tokens[$0].word == bridge.word }) else { return nil }
        return [min(old, new), max(old, new)]
    }

    var exampleCount: Int {
        guard let round, let handWord else { return 0 }
        return round.plan.examples(of: handWord, in: round.counted)
    }

    var handSelection: DictionarySelection? {
        guard let word = handWord, let clip = round?.plan.opening, let index = clip.tokenIndex(of: word),
              let page = activePage else { return nil }
        return DictionarySelection(pageID: page.id, clip: clip, tokenIndex: index)
    }

    /// Estimate the quiz with the same rules, including short decks and missed clips.
    /// A copy of the generator keeps opening the sheet from changing the answer order.
    var questionsAhead: Int {
        guard let round, let index = studyIndex else { return 0 }
        let remaining = pages[index...].prefix { $0.clip != nil }.compactMap(\.clip)
        let planner = RoundPlanner(clips: app.library.clips, words: app.library.words, levels: app.levelOf)
        var preview = generator
        return planner.tests(newWords: round.plan.newWords, missed: app.missed,
                             counted: round.counted + remaining, reviewWords: round.reviewWords, using: &preview).count
    }

    private func activate(_ id: String?) {
        if didApplyLaunchOptions { holdingFrame = false }
        guard let id, let index = pages.firstIndex(where: { $0.id == id }) else { return }
        let page = pages[index]
        if page.kind == .tests { beginTests() }
        reportViewed()
        players = players.filter { isNear($0.key) }
        guard let player = player(for: page) else {
            // A test whose clip cannot play asks at once rather than never.
            if page.kind == .tests { ask() }
            return
        }
        if let next = deck.dropFirst().first {
            self.player(for: next)?.cueForPreview()
        }
        if page.clip != nil, let previousClip {
            players[previousClip.id]?.cueForPreview()
        }
        if !didApplyLaunchOptions {
            didApplyLaunchOptions = true
            if let freeze = app.options.freezeAt {
                holdingFrame = true
                player.freeze(at: freeze)
                if page.kind == .tests { ask() }
                return
            }
        }
        start(page, player)
    }

    /// Plays the page's clip: a test plays its clip once and holds the last frame; a card holds
    /// the frame where its word is said until the card is done.
    private func start(_ page: Page, _ player: ClipPlayer) {
        guard isVisible else {
            pendingStart = page.id
            return
        }
        guard lookup == nil, !toolsOpen else { return }
        if let word = card, let clip = page.clip {
            showCard(word, in: clip, player)
            return
        }
        if page.kind == .tests {
            player.restart(repeats: false)
            return
        }
        playClip(player)
    }

    /// A clip page starts playing. The first time ever, with hands-free on, the feed says how it
    /// works and how to turn it off.
    private func playClip(_ player: ClipPlayer) {
        player.restart(slow: app.slowByDefault, repeats: !app.handsFree)
        guard app.handsFree, !app.heardHandsFree else { return }
        app.markHeardHandsFree()
        notice = Notice(title: "Hands-free is on", detail: "Each clip plays twice. Tap the dots to turn it off.", seconds: 4)
    }

    /// Logs the page in front as viewed, once per visit and only while the feed shows: that is
    /// what counts today's clips and marks a new day.
    private func reportViewed() {
        guard resumeID == nil, isVisible, let page = activePage, let clip = page.clip, lastViewed != page.id else { return }
        lastViewed = page.id
        app.events.log(.clipView(clip: clip.id))
    }

    private func syncPlayback() {
        guard !holdingFrame, leavingID == nil, returningID == nil, let activeID, let player = players[activeID], card == nil else { return }
        if isVisible, app.tab == .watch, lookup == nil, !holdingDeck, !toolsOpen {
            if !player.isPlaying && !player.isWaiting && !player.userPaused { player.play() }
        } else {
            player.pause()
        }
    }

    // MARK: What counts

    /// A clip played to its end. On the tests page the question comes up; with hands-free on, a
    /// clip page moves the feed on.
    private func clipFinished(_ pageID: String) {
        if pageID == activeID, activePage?.kind == .tests {
            CardHapticTrace.shared.mark("checkClipEnded")
            return ask()
        }
        guard pageID == activeID, activePage?.clip != nil, app.handsFree, lookup == nil else { return }
        throwClip()
    }

    /// Whether the clip has counted in this round.
    func isCounted(_ clip: Clip) -> Bool { round?.counted.contains { $0.id == clip.id } ?? false }

    /// A clip counts the first time it reaches 80% of its length, once per round, however often it
    /// repeats after that: it joins the round's counted clips and gives its EXP.
    private func count(_ clip: Clip, pageID: String) {
        guard pageID == activeID, card == nil, isVisible, lookup == nil else { return }
        guard resumeID == nil else {
            CardHapticTrace.shared.mark("historyReachedThreshold")
            return
        }
        if isCounted(clip) { CardHapticTrace.shared.mark("replayReachedThreshold") }
        credit(clip)
    }

    private func credit(_ clip: Clip) {
        guard var round, !isCounted(clip) else { return }
        round.counted.append(clip)
        self.round = round
        app.countClip(clip)
    }

    /// The learner left a clip. One that never reached 80% gives no EXP and comes back two pages
    /// later, once. A clip skipped on the way into the tests has no page left to come back on, so it
    /// stays missed.
    private func leave(_ clip: Clip, pageID: String) {
        guard let player = players[pageID], var round, !isCounted(clip) else { return }
        if StudyRules.counts(stayed: player.furthest, duration: clip.duration) {
            credit(clip)
            return
        }
        notice = Notice(title: "Too fast. That one didn't count.")
        app.events.log(.tooFast(clip: clip.id))
        guard !round.requeued.contains(clip.id), let tests = pages.lastIndex(where: { $0.kind == .tests }),
              let active = activeIndex, active < tests else { return }
        round.requeued.insert(clip.id)
        self.round = round
        pages.insert(Page(id: "\(round.number)-\(clip.id)-again", kind: .clip(clip)), at: min(tests, active + 2))
    }

    // MARK: Cards

    /// A card lands: its word is collected at level 1 and the clip holds the frame where it is said.
    /// The card speaks once it is face up.
    private func showCard(_ wordID: String, in clip: Clip, _ player: ClipPlayer) {
        app.collect(wordID, from: clip.id)
        guard let index = clip.tokenIndex(of: wordID) else { return }
        player.freeze(at: clip.tokens[index].start + 0.05)
    }

    /// The card on screen is done: the next card comes, or the opening clip plays.
    func nextCard() {
        guard var round, !round.cardsLeft.isEmpty, let opening = round.plan.opening,
              let page = activePage, let player = players[page.id] else { return }
        round.cardsLeft.removeFirst()
        self.round = round
        if let next = round.cardsLeft.first {
            showCard(next, in: opening, player)
        } else {
            playClip(player)
        }
    }

    /// The card speaks: the word in Japanese as the clip says it, then its meaning in English, both
    /// in Fumi's voice, so the sound and the meaning arrive together.
    func sayCard(_ wordID: String, in clip: Clip) {
        guard let index = clip.tokenIndex(of: wordID) else { return }
        let token = clip.tokens[index]
        WordVoice.shared.say(token.reading, meaning: token.gloss ?? app.library.words[wordID]?.shortMeaning)
    }

    // MARK: Tests

    private func beginTests() {
        guard var round, round.tests.isEmpty else { return }
        let planner = RoundPlanner(clips: app.library.clips, words: app.library.words, levels: app.levelOf)
        round.tests = planner.tests(newWords: round.plan.newWords, missed: app.missed, counted: round.counted,
                                    reviewWords: round.reviewWords, using: &generator)
        self.round = round
        if round.tests.isEmpty { finishTests() }
    }

    /// The learner picked an answer. The next test comes 1.5 seconds later.
    func answer(_ choice: Int) {
        guard var round, round.picked == nil, let test else { return }
        let change = app.answer(test, choice: choice)
        round.picked = choice
        round.change = change
        if choice == test.answer {
            round.right += 1
            if change.statusUp { round.movedUp.append(change) }
        } else {
            round.missed.append(test.wordID)
        }
        self.round = round
        let index = round.testIndex
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(StudyRules.afterAnswer))
            guard let self, self.round?.testIndex == index, self.round?.number == round.number else { return }
            self.nextTest()
        }
    }

    private func nextTest() {
        guard var round else { return }
        round.testIndex += 1
        round.picked = nil
        round.change = nil
        round.asking = false
        self.round = round
        guard round.testIndex < round.tests.count else { return finishTests() }
        if let activeID {
            players[activeID] = nil
            if let page = activePage, let player = player(for: page) { player.restart(repeats: false) } else { ask() }
        }
    }

    /// The test's clip finished: the sheet comes up with the question, and the clip rests on its
    /// last frame while the learner chooses.
    private func ask() {
        guard var round, !round.asking else { return }
        round.asking = true
        self.round = round
    }

    /// The replay button on the test's sheet: the clip plays once more and rests again.
    func replayTest() {
        guard let activeID, activePage?.kind == .tests, let test else { return }
        app.events.log(.replay(clip: test.clip.id))
        players[activeID]?.restart(repeats: false)
    }

    private func finishTests() {
        guard let round else { return }
        app.finishRound(missed: round.missed)
        pages.append(Page(id: "\(round.number)-end", kind: .roundEnd))
        advance()
    }

    /// The round end's countdown ran out or "Next word" was pressed.
    func nextRound() {
        startRound()
        advance()
    }

    // MARK: Words and the dictionary

    func mark(for token: Token) -> TokenMark {
        guard let word = token.word, let level = app.levelOf(word) else { return .none }
        if round?.plan.newWords.contains(word) == true, level == 1 { return .newWord }
        return level < StudyRules.topLevel ? .learning(level) : .none
    }

    /// The meaning under a word: the content's gloss for this token, else the word's own label.
    /// Grammar words with no gloss get none.
    func gloss(for token: Token) -> String? {
        if let gloss = token.gloss { return gloss }
        guard let word = token.word.flatMap({ app.library.words[$0] }), !word.isGrammar else { return nil }
        let short = word.shortMeaning
        return short.isEmpty || short.count > 14 ? nil : short
    }

    func openDictionary(tokenIndex: Int, in page: Page) {
        guard page.id == activeID, let clip = page.clip, clip.tokens.indices.contains(tokenIndex),
              let word = clip.tokens[tokenIndex].word else { return }
        Haptics.tap()
        app.events.log(.tokenTap(clip: clip.id, word: word))
        lookup = .preview(DictionarySelection(pageID: page.id, clip: clip, tokenIndex: tokenIndex))
    }

    func closePreview() {
        guard preview != nil else { return }
        lookup = nil
    }

    // MARK: Clip tools

    func replay(_ page: Page) {
        guard let clip = page.clip else { return }
        app.events.log(.replay(clip: clip.id))
        guard let player = players[page.id] else { return }
        player.restart(slow: player.isSlow, repeats: !app.handsFree)
    }

    /// Only Replay rewinds the sentence. Changing speed keeps the playhead and any pause.
    func slow(_ page: Page) {
        guard let clip = page.clip, let player = players[page.id] else { return }
        if !player.isSlow { app.events.log(.slow(clip: clip.id)) }
        player.setSlow(!player.isSlow)
    }

    func setSubtitles(_ mode: SubtitleMode) {
        subtitleMode = mode
        app.events.log(.subtitleMode(mode.rawValue))
    }

    func setHandsFree(_ on: Bool) {
        app.setHandsFree(on)
        app.events.log(.handsFree(on))
        if let activeID, activePage?.clip != nil { players[activeID]?.repeats = !on }
    }

    /// Only the menu can undo a like. The picture ignores double taps on a liked clip.
    func toggleLike(_ clip: Clip) {
        Haptics.tap()
        app.toggleBanger(clip.id)
    }

    func logShare(_ clip: Clip) { app.events.log(.share(clip: clip.id)) }

    func shareText(_ clip: Clip) -> String {
        "\(clip.plainSentence)\n\(clip.english)\n\nHeard on LangBang"
    }

    // MARK: Launch options

    /// `-jump` puts the feed at one state of the round for screenshots and UI tests: `clip` past
    /// the cards, `landscape` on a landscape clip, `tests` with every clip counted, `end` with every
    /// test answered right, `legendary` the same with the first tested word starting Epic, so the
    /// round end brings it to Legendary. `-dictionary` opens the dictionary on the first page's first
    /// word.
    private func applyJump() {
        guard let jump = app.options.jump else { return openDictionaryOnLaunch() }
        guard var round else { return }
        for word in round.cardsLeft {
            app.collect(word, from: round.plan.opening?.id ?? "")
            app.see(word)
        }
        round.cardsLeft = []
        self.round = round
        switch jump {
        case "landscape":
            let requested = app.options.clipID.flatMap { app.library.clip($0) }
            if let clip = requested ?? app.library.clipOrder(for: app.topics).first(where: \.isLandscape) {
                pages.insert(Page(id: "0-\(clip.id)", kind: .clip(clip)), at: 0)
            }
        case "tests", "end", "legendary":
            let clips = pages.compactMap(\.clip)
            clips.forEach(app.countClip)
            self.round?.counted = clips
            if let tests = pages.first(where: { $0.kind == .tests }) {
                didApplyLaunchOptions = true
                activeID = tests.id
                activate(tests.id)
            }
            if jump == "legendary", let first = test { app.startEpic(first.wordID) }
            if jump == "end" || jump == "legendary" {
                while let test { answer(test.answer); nextTest() }
            }
            return
        default:
            break
        }
        players = [:]
        didApplyLaunchOptions = false
        activeID = pages.first?.id
        activate(activeID)
        openDictionaryOnLaunch()
    }

    private func openDictionaryOnLaunch() {
        guard let page = activePage else { return }
        if let at = app.options.dictionaryAt, let clip = app.library.clip(at.clip), clip.tokens.indices.contains(at.token) {
            let selection = DictionarySelection(pageID: page.id, clip: clip, tokenIndex: at.token)
            lookup = app.options.openDictionary && page.clip?.id == clip.id ? .preview(selection) : .entry(selection)
            return
        }
        guard app.options.openDictionary, let clip = page.clip,
              let index = clip.tokens.firstIndex(where: { $0.word != nil }) else { return }
        lookup = .preview(DictionarySelection(pageID: page.id, clip: clip, tokenIndex: index))
    }

    // MARK: Helpers

    private func isNear(_ id: String) -> Bool {
        guard let active = activeIndex, let index = pages.firstIndex(where: { $0.id == id }) else { return false }
        return abs(active - index) <= 1
    }
}
