import Foundation

/// Where a saved word stands. Shown on the Saved list and moved by the return rule.
enum WordStatus: String, Codable {
    /// Saved, not seen again yet.
    case new
    /// Came back and the learner tapped it again, so it is still being learned.
    case comingBack
    /// Came back and the learner let it pass without a tap: recognised.
    case caught

    var label: String {
        switch self {
        case .new: "New"
        case .comingBack: "Coming back"
        case .caught: "Caught"
        }
    }
}

/// A saved word keeps the clip and sentence it came from, so the card can always show it in use.
struct SavedWord: Codable, Identifiable, Hashable {
    var id: String { wordID }
    let wordID: String
    let clipID: String
    let savedAt: Date
    var status: WordStatus
    var timesSeen: Int
}

/// A whole subtitle line saved from the rail.
struct SavedSentence: Codable, Identifiable, Hashable {
    var id: String { clipID }
    let clipID: String
    let savedAt: Date
}

/// Everything the learner has done that outlives a session. Stored as one JSON file on the device.
struct LearnerState: Codable {
    var language: String = "ja"
    var level: Level = .some
    var topics: [String] = []
    var saved: [SavedWord] = []
    var savedSentences: [SavedSentence] = []
    /// Words marked "I know this". They never get the new-word marker again.
    var known: Set<String> = []
    var caught: Int = 0
    /// Each day the learner watched at least one clip, keyed by `PracticeCalendar.key`.
    var days: [String: PracticeDay] = [:]
    /// Stickers earned, keyed by `Award.rawValue`, with when each was first earned.
    var awards: [String: Date] = [:]
    var preferences = Preferences()
}

extension LearnerState {
    /// Every field is optional on the way in, so a file written before a field existed still loads
    /// instead of dropping the learner's saved words.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let fresh = LearnerState()
        language = try values.decodeIfPresent(String.self, forKey: .language) ?? fresh.language
        level = try values.decodeIfPresent(Level.self, forKey: .level) ?? fresh.level
        topics = try values.decodeIfPresent([String].self, forKey: .topics) ?? fresh.topics
        saved = try values.decodeIfPresent([SavedWord].self, forKey: .saved) ?? fresh.saved
        savedSentences = try values.decodeIfPresent([SavedSentence].self, forKey: .savedSentences) ?? fresh.savedSentences
        known = try values.decodeIfPresent(Set<String>.self, forKey: .known) ?? fresh.known
        caught = try values.decodeIfPresent(Int.self, forKey: .caught) ?? fresh.caught
        days = try values.decodeIfPresent([String: PracticeDay].self, forKey: .days) ?? fresh.days
        awards = try values.decodeIfPresent([String: Date].self, forKey: .awards) ?? fresh.awards
        preferences = try values.decodeIfPresent(Preferences.self, forKey: .preferences) ?? fresh.preferences
    }
}

/// One day of watching: how many clips started and roughly how long the learner listened.
struct PracticeDay: Codable, Hashable {
    var clips = 0
    var seconds: Double = 0
}

/// How many clips a day the learner means to watch. A clip plays twice in about eight seconds,
/// so the minutes in `detail` are what the clips add up to.
enum DailyGoal: Int, Codable, CaseIterable, Identifiable {
    case light = 10, steady = 25, deep = 50
    var id: Int { rawValue }
    var clips: Int { rawValue }

    var title: String { "\(rawValue) clips a day" }

    var detail: String {
        switch self {
        case .light: "About a minute, while the kettle boils"
        case .steady: "About three minutes, a bus ride"
        case .deep: "About seven minutes, a whole commute"
        }
    }

    var icon: String {
        switch self {
        case .light: "cup.and.saucer.fill"
        case .steady: "tram.fill"
        case .deep: "headphones"
        }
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
    var goal: DailyGoal = .steady
    var reasons: [LearningReason] = []
    /// nil means no reminder.
    var reminder: ReminderTime?
    /// nil follows the level: Japanese and English for brand new learners, Japanese for the rest.
    var subtitles: SubtitleMode?
    var slowByDefault = false
    var haptics = true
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
    }
}

/// The feed's subtitle mode, stored as a preference by its raw value.
extension SubtitleMode: Codable {}
