import Foundation

/// Model for user search results, including friendship state.
public struct UserSearchResult: Identifiable, Sendable {
    public var id: String
    public var username: String
    public var displayName: String
    public var profileImageUrl: String?
    public var isPremium: Bool
    public var friendRequestStatus: FriendRequestStatus?

    public enum FriendRequestStatus: String, Sendable {
        case none
        case pending
        case accepted
        case sentRequest
    }

    public init(
        id: String,
        username: String,
        displayName: String,
        profileImageUrl: String?,
        isPremium: Bool,
        friendRequestStatus: FriendRequestStatus? = nil
    ) {
        self.id = id
        self.username = username
        self.displayName = displayName
        self.profileImageUrl = profileImageUrl
        self.isPremium = isPremium
        self.friendRequestStatus = friendRequestStatus
    }
}
