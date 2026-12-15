import Foundation
import Observation

/// The composition root and the app-wide learner state. Views read it from the environment;
/// feature view models take it through their initialisers.
@Observable
final class AppModel {
    let library: ContentLibrary
    let events: EventLog
    let options: LaunchOptions
    private let store: LocalStore

    private(set) var state: LearnerState { didSet { store.save(state) } }
    /// Set when EXP is earned. The level bar shows the gain once.
    var expGain: ExpGain?
    struct ExpGain: Equatable {
        let id = UUID()
        let amount: Int
    }

    enum Tab: Int, CaseIterable { case watch, talk, settings }
    var tab: Tab = .watch
    private(set) var choosingLevelAgain = false

    init(library: ContentLibrary = .bundled(), store: LocalStore = .standard, events: EventLog = EventLog(),
         options: LaunchOptions = .current) {
        self.library = library
        self.store = store
        self.events = events
        self.options = options
        if options.reset {
            store.reset()
            events.clear()
        }
        var state = store.load()
        if options.manual { state.preferences.handsFree = false }
        if let topics = options.topics { state.topics = topics }
        if options.reset && options.afterIntro { Self.finishIntro(&state, library: library) }
        self.state = state
        if options.openSettings { tab = .settings }
        if options.openTalk { tab = .talk }
        if options.seedWords { seedWords() }
        if let count = options.seedDays { seedDays(count) }
        if options.seedAwards { seedAwards() }
        Haptics.isEnabled = state.preferences.haptics
        events.onLog = { [weak self] event in
            if case .clipView(let clip) = event { self?.clipStarted(clip) }
        }
    }

    // MARK: Progress

    /// Set when the first clip of a new day starts. The day banner plays it once and clears it.
    var dayStart: DayStart?
    /// The feed, so the day banner can wait while a card, a check or the round end has the stage
    /// and drop in over the next clip instead.
    @ObservationIgnored weak var feed: FeedViewModel?
    /// True while something else has the feed: a card, a check or the round end, or the learner is
    /// on another tab. The day banner and stickers wait for it to clear.
    var stageTaken: Bool {
        tab != .watch || feed?.hidesTabBar == true || feed?.toolsOpen == true || feed?.preview != nil
    }
    /// True while the day banner is on screen. EXP waits for it, because it covers the top bar.
    var bannerUp = false
    /// True while the day banner waits for the stage. Stickers wait for this too, so the banner
    /// drops in first when the stage clears and the two never land on top of each other.
    var bannerWaiting = false
    /// A sticker landing over the feed. `id` grows so two of the same sticker still fire.
    var celebration: Celebration?
    struct Celebration: Equatable {
        let id: Int
        let award: Award
        /// The real count for clips in a row (¡15!, ¡30!); nil for everything else.
        let count: Int?
        /// First time this sticker was earned, so it just went on the shelf.
        let isNew: Bool
        /// How long to wait before it may land. It also waits for the stage and the day banner.
        let delay: Duration
    }
    /// Clips watched since launch; every fifth one lands a sticker.
    private(set) var sessionClips = 0
    struct DayStart: Equatable {
        let id = UUID()
        let streak: Int
    }

    @ObservationIgnored private var lastClip: (id: String, at: Date, duration: Double)?

    var practisedDays: Set<String> { Set(state.days.keys) }
    var streak: Int { PracticeCalendar.streak(practisedDays) }
    var longestStreak: Int { PracticeCalendar.longest(practisedDays) }
    var today: PracticeDay { state.days[PracticeCalendar.key(.now)] ?? PracticeDay() }
    var goal: DailyGoal { state.preferences.goal }
    var wordsRecalled: Int { state.recalledCount }
    var minutesListened: Int {
        Int((state.days.values.reduce(0) { $0 + $1.seconds } / 60).rounded())
    }

    /// A clip started in the feed. Counts the day, credits the clip before it with the time the
    /// learner stayed on it (at most its two plays), and marks a new day once.
    func clipStarted(_ clipID: String, at now: Date = .now) {
        let key = PracticeCalendar.key(now)
        let isNewDay = state.days[key] == nil
        var day = state.days[key] ?? PracticeDay()
        if let lastClip {
            day.seconds += max(0, min(now.timeIntervalSince(lastClip.at), lastClip.duration * 2))
        }
        lastClip = (clipID, now, library.clip(clipID)?.duration ?? 4)
        day.clips += 1
        state.days[key] = day
        sessionClips += 1
        if isNewDay {
            dayStart = DayStart(streak: streak)
            // After the day banner has had its moment.
            if streak == 3 { earn(.threeDays, delay: .seconds(3.4)) }
            if streak == 7 { earn(.sevenDays, delay: .seconds(3.4)) }
        } else if sessionClips % 5 == 0 {
            earn(.inARow(sessionClips), count: sessionClips)
        }
    }

    /// Records a sticker and lands it over the feed. A sticker that only lands once does nothing
    /// the second time. Talk calls `earn(.firstWords)` once the learner has spoken.
    func earn(_ award: Award, count: Int? = nil, delay: Duration = .zero) {
        let isNew = state.awards[award.rawValue] == nil
        guard isNew || award.repeats else { return }
        if isNew { state.awards[award.rawValue] = .now }
        celebration = Celebration(id: (celebration?.id ?? 0) + 1, award: award, count: count, isNew: isNew,
                                  delay: delay)
    }

    func hasEarned(_ award: Award) -> Bool { state.awards[award.rawValue] != nil }
    func earnedAt(_ award: Award) -> Date? { state.awards[award.rawValue] }
    var awardsEarned: Int { Award.allCases.filter(hasEarned).count }

    // MARK: Settings

    var preferences: Preferences { state.preferences }

    /// The subtitle mode a clip starts in: the learner's pick, or what suits their level.
    var subtitleDefault: SubtitleMode {
        state.preferences.subtitles ?? (state.level == .getBy ? .japanese : .all)
    }

    var slowByDefault: Bool { state.preferences.slowByDefault }
    var handsFree: Bool { state.preferences.handsFree }
    func setHandsFree(_ on: Bool) { state.preferences.handsFree = on }
    var heardHandsFree: Bool { state.preferences.heardHandsFree }
    func markHeardHandsFree() { state.preferences.heardHandsFree = true }

    func setLanguage(_ id: String) { state.language = id }
    func setLevel(_ level: Level) { state.level = level }
    func setGoal(_ goal: DailyGoal) { state.preferences.goal = goal }
    func setSubtitles(_ mode: SubtitleMode) { state.preferences.subtitles = mode }
    func setSlowByDefault(_ slow: Bool) { state.preferences.slowByDefault = slow }

    func setHaptics(_ on: Bool) {
        state.preferences.haptics = on
        Haptics.isEnabled = on
    }

    /// Turns the daily reminder on at `time`, asking for permission first. False when the phone
    /// says no, in which case the reminder stays off.
    func turnOnReminder(at time: ReminderTime) async -> Bool {
        guard await Reminders.requestPermission() else { return false }
        setReminder(time)
        return true
    }

    func setReminder(_ time: ReminderTime?) {
        state.preferences.reminder = time
        Reminders.schedule(time, word: newestWord?.written)
    }

    /// The word collected last, which the reminder names. Nil before the first card.
    var newestWord: Word? {
        state.words.filter { $0.value.number != nil }
            .max { ($0.value.number ?? 0) < ($1.value.number ?? 0) }
            .flatMap { library.words[$0.key] }
    }

    /// Clearing topics unmounts the old deck. Onboarding will plan a new one after placement.
    func resetProgress() {
        var fresh = LearnerState()
        fresh.language = state.language
        fresh.preferences = state.preferences
        fresh.preferences.heardHandsFree = false
        choosingLevelAgain = true
        state = fresh
        tab = .watch
        expGain = nil
        celebration = nil
        dayStart = nil
        bannerWaiting = false
        bannerUp = false
        sessionClips = 0
        lastClip = nil
        if let reminder = preferences.reminder { Reminders.schedule(reminder, word: nil) }
    }

    /// Onboarding ends by picking topics, so a learner with topics has finished it.
    var hasOnboarded: Bool { !state.topics.isEmpty }
    var language: Language { Language.named(state.language) ?? Language.catalogue[0] }
    var level: Level { state.level }
    var topics: [String] { state.topics }
    /// Languages with clips in the bundle. Everything else in the catalogue shows as coming soon.
    func isLive(_ language: Language) -> Bool { language.id == library.language }

    func finishOnboarding(language: String, level: Level, topics: [String], reasons: [LearningReason],
                          goal: DailyGoal) {
        choosingLevelAgain = false
        state.language = language
        state.level = level
        state.preferences.reasons = reasons
        state.preferences.goal = goal
        setTopics(topics)
    }

    func setTopics(_ topics: [String]) {
        state.topics = topics
        events.log(.topicsChanged(topics))
    }

    // MARK: Study

    /// The band below which words start known: the placement result, else study.json's default.
    var placementBand: Int { state.placementBand ?? library.study.placement.defaultResult }
    var hasPlaced: Bool { state.placementBand != nil }

    /// A word's level, 1 to 4, or nil for a word the learner has never met.
    func levelOf(_ wordID: String) -> Int? {
        state.level(of: wordID, in: library.words, defaultBand: library.study.placement.defaultResult)
    }

    var exp: Int { state.exp }
    var expLevel: Int { Exp.level(for: state.exp) }
    var expProgress: Double { Exp.progress(for: state.exp) }
    var wordsSeen: Int { state.seenWords.count { library.words[$0]?.isName == false } }
    var missed: [String] { state.missed }
    var watched: Set<String> { state.watched }

    /// Every word met, newest first, including an explicitly taught です.
    var collection: [CollectedWord] {
        state.metWords.compactMap { id -> CollectedWord? in
            guard let word = library.words[id], canCollect(word), let level = levelOf(id) else { return nil }
            let record = state.words[id]
            let clipID = record?.clipID ?? library.clips.first { $0.contains(id) }?.id
            return CollectedWord(word: word, level: level, status: record?.status ?? .common, number: record?.number,
                                 clipID: clipID, metAt: record?.metAt ?? .distantPast)
        }
        .sorted { ($0.number ?? 0, $0.metAt) > ($1.number ?? 0, $1.metAt) }
    }

    func setPlacement(band: Int) {
        state.placementBand = band
        events.log(.placement(band: band))
    }

    /// A new-word card landed.
    func collect(_ wordID: String, from clipID: String) {
        state.collect(wordID, from: clipID)
        events.log(.collect(clip: clipID, word: wordID))
        // The reminder names the newest word.
        if let reminder = state.preferences.reminder { setReminder(reminder) }
    }

    /// The new-word card flew into the words counter: the counter counts its word.
    func see(_ wordID: String) {
        state.seenWords.insert(wordID)
    }

    /// `-jump legendary`: the word starts the round two right answers in, on an Epic card.
    func startEpic(_ wordID: String) {
        var record = state.words[wordID] ?? WordRecord(level: 3)
        record.rightAnswers = 2
        state.words[wordID] = record
    }

    /// The learner stayed for 80% of a clip.
    func countClip(_ clip: Clip) {
        state.countClip(clip)
        expGain = ExpGain(amount: Exp.clip)
        events.log(.clipCounted(clip: clip.id))
    }

    /// A test answered. Returns how the word and its card moved, for the card that pops out of the
    /// answer. Award the points with the choice so an interrupted animation cannot lose the notice.
    func answer(_ test: TestQuestion, choice: Int) -> LevelChange {
        let right = choice == test.answer
        let change = state.answer(test.wordID, right: right, current: levelOf(test.wordID), in: test.clip.id)
        if right { expGain = ExpGain(amount: Exp.rightAnswer) }
        events.log(.answer(clip: test.clip.id, word: test.wordID, right: right))
        if change.to == StudyRules.topLevel, change.movedUp { earn(.firstCatch, delay: .seconds(1.6)) }
        return change
    }

    /// The round's tests are done. The round counts toward today's goal, and the goal's sticker
    /// lands on the round that reaches it.
    func finishRound(missed: [String], at now: Date = .now) {
        state.finishRound(missed: missed)
        let key = PracticeCalendar.key(now)
        var day = state.days[key] ?? PracticeDay()
        day.rounds += 1
        state.days[key] = day
        expGain = ExpGain(amount: Exp.round)
        events.log(.roundEnd(missed: missed.count))
        earn(.firstSave, delay: .seconds(1))
        if day.rounds == goal.rounds { earn(.dailyGoal, delay: .seconds(1)) }
    }

    /// "I know this word" in the dictionary.
    func markKnown(_ wordID: String, in clipID: String) {
        state.markKnown(wordID)
        events.log(.knowIt(clip: clipID, word: wordID))
    }

    func isBanger(_ clipID: String) -> Bool { state.bangers.contains(clipID) }

    /// Banger, the like button. A second press takes it back.
    func toggleBanger(_ clipID: String) {
        if state.bangers.remove(clipID) == nil {
            state.bangers.insert(clipID)
            events.log(.banger(clip: clipID))
        }
    }

    /// Reporting a clip writes one line to the local event log and nothing else.
    func report(_ clipID: String, reason: String) {
        events.log(.report(clip: clipID, reason: reason))
    }

    /// Grammar enters the collection only when the learner received a card for it.
    private func canCollect(_ word: Word) -> Bool {
        !word.isName && (!word.isGrammar || state.words[word.id]?.number != nil)
    }

    /// Replay the first round through the scoring rules for second-round simulator checks.
    private static func finishIntro(_ state: inout LearnerState, library: ContentLibrary) {
        state.placementBand = 0
        let levels = { [state] (id: String) in state.level(of: id, in: library.words, defaultBand: 0) }
        let plan = RoundPlanner.plan(clips: library.clips, words: library.words, levels: levels, watched: [])
        guard let opening = plan.opening, let word = plan.newWords.first else { return }
        state.collect(word, from: opening.id)
        let clips = [opening] + plan.clips
        for clip in clips { state.countClip(clip) }
        var seed = SeededGenerator(seed: 7)
        let planner = RoundPlanner(clips: library.clips, words: library.words, levels: levels)
        for check in planner.tests(newWords: plan.newWords, missed: [], counted: clips, using: &seed) {
            _ = state.answer(check.wordID, right: true, current: levels(check.wordID), in: check.clip.id)
        }
        state.finishRound(missed: [])
    }

    var collectible: [Word] { library.words.values.filter { canCollect($0) }.sorted { $0.id < $1.id } }

    /// A few words at every level and status, one needing a refresh, so Your words and the cards
    /// have something to show. めちゃくちゃ and konbini are the awkward ones: the longest word a card
    /// shows, and a meaning of two words.
    private func seedWords() {
        let picks: [(String, Int)] = [("saikou", 1), ("shiomusubi", 2), ("gohan", 3), ("oishii", 4),
                                      ("karaage", 1), ("isshoni", 2),
                                      ("mechakucha", 1), ("konbini", 2)]
        for (offset, pick) in picks.enumerated() where library.words[pick.0] != nil {
            let clipID = library.clips.first { $0.contains(pick.0) }?.id
            state.words[pick.0] = WordRecord(level: pick.1, number: offset + 1, clipID: clipID,
                                             metAt: .now.addingTimeInterval(Double(-offset) * 3600),
                                             rightAnswers: pick.1 - 1, needsRefresh: pick.0 == "isshoni")
            state.seenWords.insert(pick.0)
        }
        state.exp = 640
    }

    /// A few stickers already on the shelf, so it has something to show.
    private func seedAwards() {
        for (offset, award) in [Award.fiveInARow, .tenInARow, .dailyGoal, .firstSave, .threeDays].enumerated() {
            state.awards[award.rawValue] = .now.addingTimeInterval(Double(-offset) * 86_400)
        }
    }

    /// `count` days in a row ending yesterday, and an older three-day run, so the calendar has history.
    private func seedDays(_ count: Int) {
        let calendar = Calendar.current
        let offsets = Array(1...max(count, 1)) + [count + 4, count + 5, count + 6]
        for offset in offsets {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: .now) else { continue }
            state.days[PracticeCalendar.key(date)] = PracticeDay(clips: 20 + offset % 7 * 3, seconds: 150 + Double(offset % 5) * 30,
                                                                 rounds: 1 + offset % 4)
        }
    }
}

/// One card in Your words.
struct CollectedWord: Identifiable, Hashable {
    var id: String { word.id }
    let word: Word
    let level: Int
    let status: CardStatus
    /// The order it was collected in; nil for a word that started known.
    let number: Int?
    let clipID: String?
    let metAt: Date
}
