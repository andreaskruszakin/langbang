import Foundation
import Observation

/// The composition root and the app-wide learner state. Views read it from the environment;
/// feature view models take it through their initialisers.
@Observable
final class AppModel {
    enum Tab: Hashable { case watch, saved, talk }

    let library: ContentLibrary
    let events: EventLog
    let options: LaunchOptions
    private let store: LocalStore

    private(set) var state: LearnerState { didSet { store.save(state) } }
    var tab: Tab = .watch {
        didSet {
            guard tab == .watch, let clip = offscreenClip else { return }
            offscreenClip = nil
            clipStarted(clip)
        }
    }
    /// Set when a save should fly a word into the Saved tab. The root overlay plays it and clears it.
    var flyingWord: String?
    /// A short line shown over the feed ("Caught one."), cleared by the view after it shows.
    var toast: String?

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
        if let topics = options.topics { state.topics = topics }
        self.state = state
        if options.startOnSaved { tab = .saved }
        if options.startOnTalk { tab = .talk }
        if options.seedSaved { seed() }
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
    /// A sticker landing over the feed. `id` grows so two of the same sticker still fire.
    var celebration: Celebration?
    struct Celebration: Equatable {
        let id: Int
        let award: Award
        /// The real count for clips in a row (¡15!, ¡30!); nil for everything else.
        let count: Int?
        /// First time this sticker was earned, so it just went on the shelf.
        let isNew: Bool
        /// How long to wait before landing, so it doesn't fight the day banner or a closing card.
        let delay: Duration
    }
    /// Clips watched since launch; every fifth one lands a sticker.
    private(set) var sessionClips = 0
    struct DayStart: Equatable {
        let id = UUID()
        let streak: Int
    }

    @ObservationIgnored private var lastClip: (id: String, at: Date, duration: Double)?
    /// A clip the feed started while another tab was showing. It counts once the feed is on screen.
    @ObservationIgnored private var offscreenClip: String?

    var practisedDays: Set<String> { Set(state.days.keys) }
    var streak: Int { PracticeCalendar.streak(practisedDays) }
    var longestStreak: Int { PracticeCalendar.longest(practisedDays) }
    var today: PracticeDay { state.days[PracticeCalendar.key(.now)] ?? PracticeDay() }
    var goal: DailyGoal { state.preferences.goal }
    /// Words caught on a return plus words marked "I know this". Showing up doesn't add to it.
    var wordsKnown: Int { state.known.count + state.saved.filter { $0.status == .caught }.count }
    var minutesListened: Int {
        Int((state.days.values.reduce(0) { $0 + $1.seconds } / 60).rounded())
    }

    /// A clip started in the feed. Counts the day, credits the clip before it with the time the
    /// learner stayed on it (at most its two plays), and marks a new day once.
    func clipStarted(_ clipID: String, at now: Date = .now) {
        guard tab == .watch else {
            offscreenClip = clipID
            return
        }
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
        } else if day.clips == goal.clips {
            earn(.dailyGoal)
        } else if sessionClips % 5 == 0 {
            earn(.inARow(sessionClips), count: sessionClips)
        }
    }

    /// Records a sticker and lands it over the feed. A sticker that only lands once does nothing
    /// the second time. The Talk tab calls `earn(.firstWords)` once the learner has spoken.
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
        state.preferences.subtitles ?? (state.level == .getBy ? .japanese : .both)
    }

    var slowByDefault: Bool { state.preferences.slowByDefault }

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
        Reminders.schedule(time, about: topicPhrase(topics))
    }

    /// Topics as they read inside a sentence: "food and Tokyo life". Nil for no topics.
    func topicPhrase(_ ids: [String]) -> String? {
        let names = ids.compactMap { id in
            library.topic(id).map { $0.name.hasPrefix("Tokyo") ? $0.name : $0.name.lowercased() }
        }
        guard let last = names.last else { return nil }
        return names.count == 1 ? last : names.dropLast().joined(separator: ", ") + " and " + last
    }

    /// Clears what the learner has learned and the days they watched. Settings stay.
    func resetProgress() {
        state.saved = []
        state.savedSentences = []
        state.known = []
        state.caught = 0
        state.days = [:]
        state.awards = [:]
        lastClip = nil
    }

    /// Onboarding ends by picking topics, so a learner with topics has finished it.
    var hasOnboarded: Bool { !state.topics.isEmpty }
    var language: Language { Language.named(state.language) ?? Language.catalogue[0] }
    var level: Level { state.level }
    var topics: [String] { state.topics }
    var saved: [SavedWord] { state.saved.sorted { $0.savedAt > $1.savedAt } }
    var savedSentences: [SavedSentence] { state.savedSentences.sorted { $0.savedAt > $1.savedAt } }
    var caught: Int { state.caught }

    /// Languages with clips in the bundle. Everything else in the catalogue shows as coming soon.
    func isLive(_ language: Language) -> Bool { language.id == library.language }

    func finishOnboarding(language: String, level: Level, topics: [String], reasons: [LearningReason],
                          goal: DailyGoal) {
        state.language = language
        state.level = level
        state.preferences.reasons = reasons
        state.preferences.goal = goal
        setTopics(topics)
    }

    func setTopics(_ topics: [String]) {
        state.topics = topics
        events.log(.topicsChanged(topics))
        // The reminder's line names the topics.
        if let reminder = state.preferences.reminder { setReminder(reminder) }
    }

    func savedWord(_ wordID: String) -> SavedWord? { state.saved.first { $0.wordID == wordID } }
    func isKnown(_ wordID: String) -> Bool { state.known.contains(wordID) }
    func isSentenceSaved(_ clipID: String) -> Bool { state.savedSentences.contains { $0.clipID == clipID } }

    func save(_ wordID: String, from clipID: String) {
        guard savedWord(wordID) == nil else { return }
        state.saved.append(SavedWord(wordID: wordID, clipID: clipID, savedAt: .now, status: .new, timesSeen: 1))
        state.known.remove(wordID)
        events.log(.save(clip: clipID, word: wordID))
        flyingWord = library.words[wordID].map { RubySegment.parse($0.lemma).map(\.base).joined() }
        // After the card closes and the word has flown into the Saved tab.
        earn(.firstSave, delay: .seconds(1.3))
    }

    func markKnown(_ wordID: String, in clipID: String) {
        state.known.insert(wordID)
        state.saved.removeAll { $0.wordID == wordID }
        events.log(.knowIt(clip: clipID, word: wordID))
    }

    func toggleSentence(_ clipID: String) {
        if isSentenceSaved(clipID) {
            state.savedSentences.removeAll { $0.clipID == clipID }
        } else {
            state.savedSentences.append(SavedSentence(clipID: clipID, savedAt: .now))
            events.log(.saveSentence(clip: clipID))
        }
    }

    /// A returning word was tapped again: still learning. Placeholder for Lucas's mechanics.
    func returnTapped(_ wordID: String, in clipID: String) {
        guard let index = state.saved.firstIndex(where: { $0.wordID == wordID }) else { return }
        state.saved[index].status = .comingBack
        state.saved[index].timesSeen += 1
        events.log(.returnTapped(clip: clipID, word: wordID))
    }

    /// A returning word passed without a tap: caught. Placeholder for Lucas's mechanics.
    func returnRecognised(_ wordID: String, in clipID: String) {
        guard let index = state.saved.firstIndex(where: { $0.wordID == wordID }),
              state.saved[index].status != .caught else { return }
        state.saved[index].status = .caught
        state.saved[index].timesSeen += 1
        state.caught += 1
        events.log(.returnRecognised(clip: clipID, word: wordID))
        if hasEarned(.firstCatch) {
            toast = "Caught. That's \(state.caught)."
        } else {
            earn(.firstCatch)
        }
    }

    private func seed() {
        let picks: [(String, String, WordStatus)] = [
            ("saikou", "real-1", .caught), ("wasureru", "real-3", .comingBack),
            ("bikkuri", "real-4", .new), ("tamagokakegohan", "real-2", .new),
        ]
        state.saved = picks.enumerated().map { offset, pick in
            SavedWord(wordID: pick.0, clipID: pick.1, savedAt: .now.addingTimeInterval(Double(-offset) * 3600),
                      status: pick.2, timesSeen: pick.2 == .new ? 1 : 2)
        }
        state.savedSentences = [SavedSentence(clipID: "real-5", savedAt: .now)]
        state.caught = 1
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
            state.days[PracticeCalendar.key(date)] = PracticeDay(clips: 20 + offset % 7 * 3, seconds: 150 + Double(offset % 5) * 30)
        }
    }
}
