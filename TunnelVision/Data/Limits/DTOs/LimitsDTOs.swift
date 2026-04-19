import Foundation

// MARK: - Daily Limits

struct DailyLimitSelectDTO: Codable, Sendable {
    let id: UUID
    let userId: UUID
    let appName: String
    let appBundleId: String?
    let minutesPerDay: Int
    let activeDays: [Int]
    let appTokens: [String]
    let categoryTokens: [String]
    let webDomainTokens: [String]?
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case appName = "app_name"
        case appBundleId = "app_bundle_id"
        case minutesPerDay = "minutes_per_day"
        case activeDays = "active_days"
        case appTokens = "app_tokens"
        case categoryTokens = "category_tokens"
        case webDomainTokens = "web_domain_tokens"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

struct DailyLimitInsertDTO: Codable, Sendable {
    let userId: UUID
    let appName: String
    let appBundleId: String?
    let minutesPerDay: Int
    let activeDays: [Int]
    let appTokens: [String]
    let categoryTokens: [String]
    let webDomainTokens: [String]

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case appName = "app_name"
        case appBundleId = "app_bundle_id"
        case minutesPerDay = "minutes_per_day"
        case activeDays = "active_days"
        case appTokens = "app_tokens"
        case categoryTokens = "category_tokens"
        case webDomainTokens = "web_domain_tokens"
    }
}

// MARK: - Focus Schedules

struct FocusScheduleSelectDTO: Codable, Sendable {
    let id: UUID
    let userId: UUID
    let name: String
    let emoji: String
    let startHour: Int
    let startMinute: Int
    let endHour: Int
    let endMinute: Int
    let activeDays: [Int]
    let isActive: Bool
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case name, emoji
        case startHour = "start_hour"
        case startMinute = "start_minute"
        case endHour = "end_hour"
        case endMinute = "end_minute"
        case activeDays = "active_days"
        case isActive = "is_active"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

struct FocusScheduleInsertDTO: Codable, Sendable {
    let userId: UUID
    let name: String
    let emoji: String
    let startHour: Int
    let startMinute: Int
    let endHour: Int
    let endMinute: Int
    let activeDays: [Int]

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case name, emoji
        case startHour = "start_hour"
        case startMinute = "start_minute"
        case endHour = "end_hour"
        case endMinute = "end_minute"
        case activeDays = "active_days"
    }
}

struct FocusScheduleActiveUpdateDTO: Codable, Sendable {
    let isActive: Bool

    enum CodingKeys: String, CodingKey {
        case isActive = "is_active"
    }
}

// MARK: - Focus Schedule Apps

struct FocusScheduleAppSelectDTO: Codable, Sendable {
    let id: UUID
    let scheduleId: UUID
    let appName: String
    let appBundleId: String?
    let appTokens: [String]
    let categoryTokens: [String]
    let webDomainTokens: [String]?
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case scheduleId = "schedule_id"
        case appName = "app_name"
        case appBundleId = "app_bundle_id"
        case appTokens = "app_tokens"
        case categoryTokens = "category_tokens"
        case webDomainTokens = "web_domain_tokens"
        case createdAt = "created_at"
    }
}

struct FocusScheduleAppInsertDTO: Codable, Sendable {
    let scheduleId: UUID
    let appName: String
    let appBundleId: String?
    let appTokens: [String]
    let categoryTokens: [String]
    let webDomainTokens: [String]

    enum CodingKeys: String, CodingKey {
        case scheduleId = "schedule_id"
        case appName = "app_name"
        case appBundleId = "app_bundle_id"
        case appTokens = "app_tokens"
        case categoryTokens = "category_tokens"
        case webDomainTokens = "web_domain_tokens"
    }
}

// MARK: - Always Blocked Apps

struct AlwaysBlockedAppSelectDTO: Codable, Sendable {
    let id: UUID
    let userId: UUID
    let appName: String
    let appBundleId: String?
    let activeDays: [Int]
    let appTokens: [String]
    let categoryTokens: [String]
    let webDomainTokens: [String]?
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case appName = "app_name"
        case appBundleId = "app_bundle_id"
        case activeDays = "active_days"
        case appTokens = "app_tokens"
        case categoryTokens = "category_tokens"
        case webDomainTokens = "web_domain_tokens"
        case createdAt = "created_at"
    }
}

struct AlwaysBlockedAppInsertDTO: Codable, Sendable {
    let userId: UUID
    let appName: String
    let appBundleId: String?
    let activeDays: [Int]
    let appTokens: [String]
    let categoryTokens: [String]
    let webDomainTokens: [String]

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case appName = "app_name"
        case appBundleId = "app_bundle_id"
        case activeDays = "active_days"
        case appTokens = "app_tokens"
        case categoryTokens = "category_tokens"
        case webDomainTokens = "web_domain_tokens"
    }
}

// MARK: - Unlock Requests

struct UnlockRequestSelectDTO: Codable, Sendable {
    let id: UUID
    let requesterId: UUID
    let approverId: UUID
    let requestedApplicationToken: String?
    let requestedCategoryToken: String?
    let timeRequestedMinutes: Int
    let pleaMessage: String
    let responseMessage: String?
    let status: String
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case requesterId = "requester_id"
        case approverId = "approver_id"
        case requestedApplicationToken = "requested_application_token"
        case requestedCategoryToken = "requested_category_token"
        case timeRequestedMinutes = "time_requested_minutes"
        case pleaMessage = "plea_message"
        case responseMessage = "response_message"
        case status
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

struct UnlockRequestInsertDTO: Codable, Sendable {
    let requesterId: UUID
    let approverId: UUID
    let requestedApplicationToken: String?
    let requestedCategoryToken: String?
    let timeRequestedMinutes: Int
    let pleaMessage: String

    enum CodingKeys: String, CodingKey {
        case requesterId = "requester_id"
        case approverId = "approver_id"
        case requestedApplicationToken = "requested_application_token"
        case requestedCategoryToken = "requested_category_token"
        case timeRequestedMinutes = "time_requested_minutes"
        case pleaMessage = "plea_message"
    }
}

struct UnlockRequestUpdateDTO: Codable, Sendable {
    let status: String
    let responseMessage: String?

    enum CodingKeys: String, CodingKey {
        case status
        case responseMessage = "response_message"
    }
}
