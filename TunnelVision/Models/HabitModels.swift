import Foundation

// MARK: - Habit core types used by HabitCreation

enum HabitType: String, Codable, CaseIterable, Identifiable {
    case schedule
    case track
    case timer
    var id: String { rawValue }
}

enum HabitUnit: String, Codable, CaseIterable, Identifiable {
    case cups
    case ml
    case times
    case steps
    var id: String { rawValue }
}

/// Transient draft used by the ViewModel and encoded by the service
struct HabitDraft: Encodable {
    // Common
    var name: String
    var emoji: String?
    var type: HabitType
    var selectedDays: Set<Int> // 1=Mon ... 7=Sun
    var reminderOn: Bool
    var reminderAt: DateComponents? // hour/min only
    var timezone: String? // Olson ID
    var visionTag: String? // Optional label/category selected in UI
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

    init(
        name: String = "",
        emoji: String? = nil,
        type: HabitType = .schedule,
        selectedDays: Set<Int> = Set(1...7),
        reminderOn: Bool = false,
        reminderAt: DateComponents? = nil,
        timezone: String? = TimeZone.current.identifier,
        visionTag: String? = nil,
        fromTime: DateComponents? = nil,
        toTime: DateComponents? = nil,
        goalEnabled: Bool = true,
        goalValue: Int? = 1,
        goalUnit: String? = HabitUnit.cups.rawValue,
        durationSeconds: Int? = nil,
        blockedApps: [String] = []
    ) {
        self.name = name
        self.emoji = emoji
        self.type = type
        self.selectedDays = selectedDays
        self.reminderOn = reminderOn
        self.reminderAt = reminderAt
        self.timezone = timezone
        self.visionTag = visionTag
        self.fromTime = fromTime
        self.toTime = toTime
        self.goalEnabled = goalEnabled
        self.goalValue = goalValue
        self.goalUnit = goalUnit
        self.durationSeconds = durationSeconds
        self.blockedApps = blockedApps
    }
}


