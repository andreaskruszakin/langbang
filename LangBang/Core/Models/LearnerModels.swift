import Foundation

/// Where one word stands for this learner. A word with no record is unknown, unless the placement
/// test put its band at the top level (see `LearnerState.level(of:in:)`).
struct WordRecord: Codable, Hashable {
    /// 1 to 3 while it is being learned, 4 at the top level.
    var level: Int
    /// The order it was collected in, from its new-word card. Nil for a word that started known.
    var number: Int?
    /// The clip the learner met it in, for the frame on its card.
    var clipID: String?
    var metAt: Date?
    /// Only counted clips change review priority. Replays leave it alone.
    var lastHeardAt: Date?
    /// Right answers about the word in checks, capped at `CardStatus.rightAnswersToTop`. Its card's
    /// status is this plus one. Never goes down.
    var rightAnswers = 0
    /// The last check on the word went wrong: its card says "Needs a refresh" until the next right
    /// answer. The status stays where it was.
    var needsRefresh = false
}

extension WordRecord {
    /// Records saved before cards earned a status load as Common with nothing to refresh.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        level = try values.decode(Int.self, forKey: .level)
        number = try values.decodeIfPresent(Int.self, forKey: .number)
        clipID = try values.decodeIfPresent(String.self, forKey: .clipID)
        metAt = try values.decodeIfPresent(Date.self, forKey: .metAt)
        lastHeardAt = try values.decodeIfPresent(Date.self, forKey: .lastHeardAt)
        rightAnswers = try values.decodeIfPresent(Int.self, forKey: .rightAnswers) ?? 0
        needsRefresh = try values.decodeIfPresent(Bool.self, forKey: .needsRefresh) ?? false
    }

    var status: CardStatus { CardStatus(rightAnswers: rightAnswers) }
}

/// Everything the learner has done that outlives a session. Stored as one JSON file on the device.
struct LearnerState: Codable {
    var language: String = "ja"
    var level: Level = .some
    var topics: [String] = []
    /// Every word with a level, keyed by word id.
    var words: [String: WordRecord] = [:]
    /// The band the placement test reached: every word at or below it starts at the top level.
    /// Nil until the test runs or is skipped; the app then uses `study.json`'s default result.
    var placementBand: Int?
    /// Clips that counted at least once (the learner stayed for 80% of them).
    var watched: Set<String> = []
    /// Different words heard in clips that counted.
    var seenWords: Set<String> = []
    /// Words answered wrong last round. They go first in line for the next round's tests.
    var missed: [String] = []
    var exp = 0
    /// Clips the learner pressed Banger on.
    var bangers: Set<String> = []
    /// Each day the learner watched at least one clip, keyed by `PracticeCalendar.key`.
    var days: [String: PracticeDay] = [:]
    /// Stickers earned, keyed by `Award.rawValue`, with when each was first earned.
    var awards: [String: Date] = [:]
    var preferences = Preferences()

    private enum CodingKeys: String, CodingKey {
        case language, level, topics, words, placementBand, watched, seenWords, missed, exp, bangers, days, awards,
             preferences
    }

    /// v0's keys. Read once on the way in and turned into word records, never written again.
    private enum LegacyKeys: String, CodingKey { case saved, known }
    private struct LegacySaved: Decodable {
        let wordID: String
        let clipID: String
        let savedAt: Date
        let status: String
    }
}

extension LearnerState {
    /// Every field is optional on the way in, so a file written before a field existed still loads
    /// instead of dropping what the learner has done. A v0 file's saved words become level 1 records
    /// (level 4 for a caught one), numbered in the order they were saved, and "I know this" words
    /// become level 4.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let fresh = LearnerState()
        language = try values.decodeIfPresent(String.self, forKey: .language) ?? fresh.language
        level = try values.decodeIfPresent(Level.self, forKey: .level) ?? fresh.level
        topics = try values.decodeIfPresent([String].self, forKey: .topics) ?? fresh.topics
        words = try values.decodeIfPresent([String: WordRecord].self, forKey: .words) ?? fresh.words
        placementBand = try values.decodeIfPresent(Int.self, forKey: .placementBand)
        watched = try values.decodeIfPresent(Set<String>.self, forKey: .watched) ?? fresh.watched
        seenWords = try values.decodeIfPresent(Set<String>.self, forKey: .seenWords) ?? fresh.seenWords
        missed = try values.decodeIfPresent([String].self, forKey: .missed) ?? fresh.missed
        exp = try values.decodeIfPresent(Int.self, forKey: .exp) ?? fresh.exp
        bangers = try values.decodeIfPresent(Set<String>.self, forKey: .bangers) ?? fresh.bangers
        days = try values.decodeIfPresent([String: PracticeDay].self, forKey: .days) ?? fresh.days
        awards = try values.decodeIfPresent([String: Date].self, forKey: .awards) ?? fresh.awards
        preferences = try values.decodeIfPresent(Preferences.self, forKey: .preferences) ?? fresh.preferences

        let legacy = try decoder.container(keyedBy: LegacyKeys.self)
        let saved = (try? legacy.decodeIfPresent([LegacySaved].self, forKey: .saved)) ?? []
        for (offset, word) in saved.sorted(by: { $0.savedAt < $1.savedAt }).enumerated() where words[word.wordID] == nil {
            words[word.wordID] = WordRecord(level: word.status == "caught" ? 4 : 1, number: offset + 1,
                                            clipID: word.clipID, metAt: word.savedAt)
        }
        let known = (try? legacy.decodeIfPresent(Set<String>.self, forKey: .known)) ?? []
        for word in known where words[word] == nil {
            words[word] = WordRecord(level: 4)
        }
    }
}

/// One day of watching: how many clips started, roughly how long the learner listened, and how
/// many rounds they finished, which is what the daily goal counts.
struct PracticeDay: Codable, Hashable {
    var clips = 0
    var seconds: Double = 0
    var rounds = 0
}

extension PracticeDay {
    /// A day saved before rounds were counted loads with none.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        clips = try values.decodeIfPresent(Int.self, forKey: .clips) ?? clips
        seconds = try values.decodeIfPresent(Double.self, forKey: .seconds) ?? seconds
        rounds = try values.decodeIfPresent(Int.self, forKey: .rounds) ?? rounds
    }
}

/// Onboarding, Your progress, the daily sticker and Settings all count completed rounds.
enum DailyGoal: Int, CaseIterable, Identifiable {
    case one = 1, three = 3, six = 6
    var id: Int { rawValue }
    var rounds: Int { rawValue }
    var minutes: Int { rounds * 2 }
    /// One new word a round, every day for thirty days: 30, 90 or 180. Onboarding's Result says it.
    var wordsPerMonth: Int { rounds * 30 }

    /// "3 rounds", or "1 round".
    var label: String { Self.count(rounds) }
    var title: String { "\(label) a day" }
    var detail: String { "About \(minutes) minutes" }

    var icon: String {
        switch self {
        case .one: "cup.and.saucer.fill"
        case .three: "tram.fill"
        case .six: "moon.stars.fill"
        }
    }

    /// "1 round", "3 rounds": one of a thing reads without a plural.
    static func count(_ rounds: Int) -> String { rounds == 1 ? "1 round" : "\(rounds) rounds" }

    /// The goal closest to a number of rounds a day.
    static func nearest(rounds: Double) -> DailyGoal {
        allCases.min { abs(Double($0.rounds) - rounds) < abs(Double($1.rounds) - rounds) } ?? .three
    }
}

/// Saved as its number of rounds. A goal saved before rounds existed was a number of clips (10, 25
/// or 50), none of which is a round count, so it loads as the goal nearest the same clips in rounds:
/// 10 clips is 1 round, 25 is 3, 50 is 6.
extension DailyGoal: Codable {
    init(from decoder: Decoder) throws {
        let saved = try decoder.singleValueContainer().decode(Int.self)
        self = DailyGoal(rawValue: saved) ?? .nearest(rounds: Double(saved) / Double(StudyRules.clipsPerRound))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// Why the learner wants the language. Picks the first topics and the plan's wording.
enum LearningReason: String, Codable, CaseIterable, Identifiable {
    case travel, anime, work, people, moving, curious
    var id: String { rawValue }

    var title: String {
        switch self {
        case .travel: "Travel"
        case .anime: "Anime and games"
        case .work: "Work"
        case .people: "Partner or family"
        case .moving: "Moving there"
        case .curious: "Just because"
        }
    }

    var detail: String {
        switch self {
        case .travel: "Order food, ask the way, read the signs"
        case .anime: "Follow along without the subtitles"
        case .work: "Talk with colleagues and clients"
        case .people: "Talk with people you love in their language"
        case .moving: "Get through the day in a new place"
        case .curious: "It sounds good, and that's enough"
        }
    }

    var icon: String {
        switch self {
        case .travel: "airplane"
        case .anime: "gamecontroller.fill"
        case .work: "briefcase.fill"
        case .people: "heart.fill"
        case .moving: "house.fill"
        case .curious: "sparkles"
        }
    }

    /// The topics this reason starts the learner on, when they haven't picked any yet.
    var topics: [String] {
        switch self {
        case .travel: ["food", "tokyo"]
        case .anime: ["anime"]
        case .work, .moving: ["tokyo"]
        case .people: ["food"]
        case .curious: []
        }
    }
}

/// A daily reminder's clock time, in the learner's own time zone.
struct ReminderTime: Codable, Hashable {
    var hour: Int
    var minute: Int

    static let presets: [(moment: String, time: ReminderTime)] = [
        ("Morning", ReminderTime(hour: 8, minute: 0)),
        ("Lunch", ReminderTime(hour: 12, minute: 30)),
        ("After work", ReminderTime(hour: 18, minute: 0)),
        ("Evening", ReminderTime(hour: 20, minute: 0)),
        ("Before bed", ReminderTime(hour: 22, minute: 0)),
    ]

    var date: Date { Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now }
    var label: String { date.formatted(date: .omitted, time: .shortened) }
}

extension ReminderTime {
    init(_ date: Date) {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        self.init(hour: parts.hour ?? 20, minute: parts.minute ?? 0)
    }
}

/// What the learner set in onboarding and Settings.
struct Preferences: Codable, Equatable {
    var goal: DailyGoal = .three
    var reasons: [LearningReason] = []
    /// nil means no reminder.
    var reminder: ReminderTime?
    /// nil follows the level: every row for brand new learners, Japanese only for the rest.
    var subtitles: SubtitleMode?
    var slowByDefault = false
    var haptics = true
    /// Hands-free: a bang plays once and the next comes by itself, and the round end runs its
    /// countdown, so the learner can watch without touching the phone, as the brand brief asks. On
    /// until the learner turns it off; with it off a bang repeats until a swipe. A value saved under
    /// this key wins; the first build's `autoplay` key is left unread.
    var handsFree = true
    /// The feed said once, on the first bang, how hands-free works and how to turn it off.
    var heardHandsFree = false
}

extension Preferences {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        goal = try values.decodeIfPresent(DailyGoal.self, forKey: .goal) ?? goal
        reasons = try values.decodeIfPresent([LearningReason].self, forKey: .reasons) ?? reasons
        reminder = try values.decodeIfPresent(ReminderTime.self, forKey: .reminder)
        subtitles = try values.decodeIfPresent(SubtitleMode.self, forKey: .subtitles)
        slowByDefault = try values.decodeIfPresent(Bool.self, forKey: .slowByDefault) ?? slowByDefault
        haptics = try values.decodeIfPresent(Bool.self, forKey: .haptics) ?? haptics
        handsFree = try values.decodeIfPresent(Bool.self, forKey: .handsFree) ?? handsFree
        heardHandsFree = try values.decodeIfPresent(Bool.self, forKey: .heardHandsFree) ?? heardHandsFree
    }
}

/// How the subtitle line shows, stored as a preference by its raw value. v0's `japanese` and `both`
/// keep their raw values, so a stored pick still loads.
enum SubtitleMode: String, Codable, CaseIterable {
    /// Reading, word, level mark and meaning per word, and the English line under them.
    case all = "both"
    case japanese
    case off

    var label: String {
        switch self {
        case .all: "All rows"
        case .japanese: "Japanese only"
        case .off: "Off"
        }
    }
}
