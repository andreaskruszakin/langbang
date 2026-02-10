import Foundation

public struct HabitProgressRow: Decodable {
    public let user_id: UUID
    public let habit_id: UUID
    public let day_key: String
    
    public init(user_id: UUID, habit_id: UUID, day_key: String) {
        self.user_id = user_id
        self.habit_id = habit_id
        self.day_key = day_key
    }
}

public struct HabitBuddyRow: Decodable, Sendable {
    public let habitId: UUID
    public let buddyUserId: UUID
    public let buddyName: String
    public let buddyAvatarURL: String?

    enum CodingKeys: String, CodingKey {
        case habitId = "habit_id"
        case buddyUserId = "buddy_user_id"
        case buddyName = "buddy_name"
        case buddyAvatarURL = "buddy_avatar_url"
    }
}

public struct HabitBuddyInviteIncomingRow: Decodable, Sendable {
    public let inviteId: UUID
    public let habitId: UUID
    public let habitTitle: String
    public let inviteeUserId: UUID
    public let inviterUserId: UUID
    public let inviterUsername: String
    public let inviterDisplayName: String
    public let inviterAvatarURL: String?
    public let inviterIsPremium: Bool
    public let status: String
    public let createdAt: String

    enum CodingKeys: String, CodingKey {
        case inviteId = "invite_id"
        case habitId = "habit_id"
        case habitTitle = "habit_title"
        case inviteeUserId = "invitee_user_id"
        case inviterUserId = "inviter_user_id"
        case inviterUsername = "inviter_username"
        case inviterDisplayName = "inviter_display_name"
        case inviterAvatarURL = "inviter_avatar_url"
        case inviterIsPremium = "inviter_is_premium"
        case status = "status"
        case createdAt = "created_at"
    }
}
