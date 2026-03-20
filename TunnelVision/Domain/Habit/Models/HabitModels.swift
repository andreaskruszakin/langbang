import Foundation

// MARK: - Habit core types used by HabitCreation

public enum HabitType: String, CaseIterable, Identifiable, Sendable, Codable {
    case schedule
    case track
    case timer
    public var id: String { rawValue }
}

public enum HabitUnit: String, CaseIterable, Identifiable, Sendable {
    // Put "times" at the top of the menu
    case times
    case cups
    case litres
    case steps
    case reps

    public var id: String { rawValue }
}

/// Transient draft used by the ViewModel and encoded by the service
public struct HabitDraft: Identifiable, Sendable {
    /// Unique ID for sheet presentation (not persisted)
    public let id: UUID = UUID()
    
    public static let defaultEmoji = "🔥"
    
    /// Pool of habit-related emojis for random selection
    public static let randomEmojiPool: [String] = [
        "🔥", "💪", "🏃", "🧘", "📚", "💧", "🎯", "⭐️", "🌟", "✨",
        "🏋️", "🚴", "🧠", "💡", "📝", "🎨", "🎵", "🌱", "🍎", "💤",
        "☀️", "🌙", "⚡️", "🎮", "📱", "💻", "🏠", "🧹", "🍳", "🥗",
        "🏆", "🎖️", "🥇", "💎", "🔮", "🎲", "🎸", "📷", "✍️", "🗣️"
    ]
    
    /// Returns a random emoji from the pool
    public static func randomEmoji() -> String {
        randomEmojiPool.randomElement() ?? defaultEmoji
    }

    /// When non-nil, indicates this draft is editing an existing habit.
    /// The save operation will update instead of create.
    public var existingHabitId: UUID?

    // Common
    public var name: String
    public var emoji: String?
    public var type: HabitType
    public var selectedDays: Set<Int> // 1=Mon ... 7=Sun
    public var frequencyPerWeekTarget: Int?
    public var reminderOn: Bool
    public var reminderAt: DateComponents? // hour/min only
    public var timezone: String? // Olson ID
    public var visionId: UUID? // Persisted vision group identifier
    public var visionTag: String? // Optional label/category selected in UI
    public var visionEmoji: String? // Emoji associated with the selected vision (never synced with habit emoji)
    public var blockedApps: [String] // names or bundle identifiers

    // Schedule
    public var fromTime: DateComponents?
    public var toTime: DateComponents?

    // Track
    public var goalEnabled: Bool
    public var goalValue: Int?
    public var goalUnit: String? // preset or custom
    public var healthSync: HabitHealthSyncDraft?

    // Timer
    public var durationSeconds: Int?

    /// Returns true if this draft is editing an existing habit (vs creating new)
    public var isEditing: Bool { existingHabitId != nil }

    public init(
        existingHabitId: UUID? = nil,
        name: String = "",
        emoji: String? = nil,
        type: HabitType = .track,
        selectedDays: Set<Int> = [],
        frequencyPerWeekTarget: Int? = nil,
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
        healthSync: HabitHealthSyncDraft? = nil,
        durationSeconds: Int? = nil,
        blockedApps: [String] = []
    ) {
        self.existingHabitId = existingHabitId
        self.name = name
        self.emoji = emoji
        self.type = type
        self.selectedDays = selectedDays
        self.frequencyPerWeekTarget = frequencyPerWeekTarget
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
        self.healthSync = healthSync
        self.durationSeconds = durationSeconds
        self.blockedApps = blockedApps
    }
}

public extension HabitDraft {
    /// Returns the emoji string, falling back to the app-wide default when blank.
    var normalizedEmoji: String {
        let trimmed = (emoji ?? "").trimmed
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
        frequencyPerWeekTarget == other.frequencyPerWeekTarget &&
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
        healthSync == other.healthSync &&
        durationSeconds == other.durationSeconds
    }
}
