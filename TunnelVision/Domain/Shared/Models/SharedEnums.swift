import Foundation

public enum FrequencyType: String, CaseIterable, Sendable, Codable {
    case none = "none"
    case daily = "daily"
    case weekdays = "weekdays"
    case weekends = "weekends"
    case weekly = "weekly"
    case custom = "custom"
}

public enum ProgressUnit: String, CaseIterable, Sendable, Codable {
    case reps = "reps"
    case seconds = "seconds"
    case percent = "percent"
}

public enum FriendStatus: String, CaseIterable, Sendable, Codable {
    case pending = "pending"
    case accepted = "accepted"
    case blocked = "blocked"
}