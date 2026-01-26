import Foundation

public enum FrequencyType: String, Codable, CaseIterable, Sendable {
    case none = "none"
    case daily = "daily"
    case weekdays = "weekdays"
    case weekends = "weekends"
    case weekly = "weekly"
    case custom = "custom"
}

public enum ProgressUnit: String, Codable, CaseIterable, Sendable {
    case reps = "reps"
    case seconds = "seconds"
    case percent = "percent"
}

public enum FriendStatus: String, Codable, CaseIterable, Sendable {
    case pending = "pending"
    case accepted = "accepted"
    case blocked = "blocked"
}
