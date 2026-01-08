import Foundation

// MARK: - Habit core types used by HabitCreation

enum HabitType: String, Codable, CaseIterable, Identifiable {
    case schedule
    case track
    case timer
    var id: String { rawValue }
}

enum HabitUnit: String, CaseIterable, Identifiable, Codable {
    // Put "times" at the top of the menu
    case times
    case cups
    case litres
    case steps
    case reps

    var id: String { rawValue }

    // Backward-compatible decoding: accept old "ml" and map to "litres"
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        if value == "ml" {
            self = .litres
            return
        }
        if let unit = HabitUnit(rawValue: value) {
            self = unit
            return
        }
        // Fallback: default to .times if unknown
        self = .times
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(self.rawValue)
    }
}

/// Transient draft used by the ViewModel and encoded by the service
struct HabitDraft: Encodable, Identifiable {
    /// Unique ID for sheet presentation (not persisted)
    let id: UUID = UUID()
    
    static let defaultEmoji = "🔥"
    
    /// Pool of habit-related emojis for random selection
    static let randomEmojiPool: [String] = [
        "🔥", "💪", "🏃", "🧘", "📚", "💧", "🎯", "⭐️", "🌟", "✨",
        "🏋️", "🚴", "🧠", "💡", "📝", "🎨", "🎵", "🌱", "🍎", "💤",
        "☀️", "🌙", "⚡️", "🎮", "📱", "💻", "🏠", "🧹", "🍳", "🥗",
        "🏆", "🎖️", "🥇", "💎", "🔮", "🎲", "🎸", "📷", "✍️", "🗣️"
    ]
    
    /// Returns a random emoji from the pool
    static func randomEmoji() -> String {
        randomEmojiPool.randomElement() ?? defaultEmoji
    }

    /// When non-nil, indicates this draft is editing an existing habit.
    /// The save operation will update instead of create.
    var existingHabitId: UUID?

    // Common
    var name: String
    var emoji: String?
    var type: HabitType
    var selectedDays: Set<Int> // 1=Mon ... 7=Sun
    var reminderOn: Bool
    var reminderAt: DateComponents? // hour/min only
    var timezone: String? // Olson ID
    var visionId: UUID? // Persisted vision group identifier
    var visionTag: String? // Optional label/category selected in UI
    var visionEmoji: String? // Emoji associated with the selected vision (never synced with habit emoji)
    var blockedApps: [String] // names or bundle identifiers

    // Schedule
    var fromTime: DateComponents?
    var toTime: DateComponents?

    // Track
    var goalEnabled: Bool
    var goalValue: Int?
    var goalUnit: String? // preset or custom

    // Timer
    var durationSeconds: Int?

    /// Returns true if this draft is editing an existing habit (vs creating new)
    var isEditing: Bool { existingHabitId != nil }

    init(
        existingHabitId: UUID? = nil,
        name: String = "",
        emoji: String? = nil,
        type: HabitType = .schedule,
        selectedDays: Set<Int> = [],
        reminderOn: Bool = false,
        reminderAt: DateComponents? = nil,
        timezone: String? = TimeZone.current.identifier,
        visionId: UUID? = nil,
        visionTag: String? = nil,
        visionEmoji: String? = nil,
        fromTime: DateComponents? = nil,
        toTime: DateComponents? = nil,
        goalEnabled: Bool = false,
        goalValue: Int? = 1,
        goalUnit: String? = HabitUnit.times.rawValue,
        durationSeconds: Int? = nil,
        blockedApps: [String] = []
    ) {
        self.existingHabitId = existingHabitId
        self.name = name
        self.emoji = emoji
        self.type = type
        self.selectedDays = selectedDays
        self.reminderOn = reminderOn
        self.reminderAt = reminderAt
        self.timezone = timezone
        self.visionId = visionId
        self.visionTag = visionTag
        self.visionEmoji = visionEmoji
        self.fromTime = fromTime
        self.toTime = toTime
        self.goalEnabled = goalEnabled
        self.goalValue = goalValue
        self.goalUnit = goalUnit
        self.durationSeconds = durationSeconds
        self.blockedApps = blockedApps
    }
    
    // Exclude `id` from encoding (it's only for SwiftUI sheet presentation)
    private enum CodingKeys: String, CodingKey {
        case existingHabitId, name, emoji, type, selectedDays, reminderOn, reminderAt
        case timezone, visionId, visionTag, visionEmoji, blockedApps
        case fromTime, toTime, goalEnabled, goalValue, goalUnit, durationSeconds
    }
}

extension HabitDraft {
    /// Returns the emoji string, falling back to the app-wide default when blank.
    var normalizedEmoji: String {
        let trimmed = (emoji ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Self.defaultEmoji : trimmed
    }

    /// Ensures the draft stores the default emoji when none was provided.
    mutating func ensureDefaultEmoji() {
        emoji = normalizedEmoji
    }

    /// Returns a copy of the draft with the default emoji applied when missing.
    func ensuringDefaultEmoji() -> HabitDraft {
        var copy = self
        copy.ensureDefaultEmoji()
        return copy
    }

    /// Semantic equality ignoring transient `id`
    func isSemanticallyEqual(to other: HabitDraft) -> Bool {
        return existingHabitId == other.existingHabitId &&
        name == other.name &&
        emoji == other.emoji &&
        type == other.type &&
        selectedDays == other.selectedDays &&
        reminderOn == other.reminderOn &&
        reminderAt == other.reminderAt &&
        timezone == other.timezone &&
        visionId == other.visionId &&
        visionTag == other.visionTag &&
        visionEmoji == other.visionEmoji &&
        blockedApps == other.blockedApps &&
        fromTime == other.fromTime &&
        toTime == other.toTime &&
        goalEnabled == other.goalEnabled &&
        goalValue == other.goalValue &&
        goalUnit == other.goalUnit &&
        durationSeconds == other.durationSeconds
    }
}
