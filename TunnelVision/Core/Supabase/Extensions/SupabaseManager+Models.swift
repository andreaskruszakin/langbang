import Foundation

/// Model type definitions for SupabaseManager.
/// These nested types are used throughout the codebase.
extension SupabaseManager {
    
    // MARK: - Friend Models
    
    /// Model for friend requests.
    struct FriendRequest: Codable, Identifiable {
        var id: UUID?
        var requester_id: UUID
        var addressee_id: UUID
        var status: String // "pending", "accepted", "declined"
        var created_at: Date?
    }
    
    /// Model for user search results.
    struct UserSearchResult: Codable, Identifiable {
        var id: String
        var username: String
        var displayName: String
        var profile_image_url: String?
        var isPremium: Bool
        
        var friendRequestStatus: FriendRequestStatus?
        
        enum FriendRequestStatus: Codable {
            case none
            case pending
            case accepted
            case sentRequest
        }
        
        enum CodingKeys: String, CodingKey {
            case id, username, displayName, profile_image_url
            case isPremium = "is_premium"
        }
        
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(String.self, forKey: .id)
            username = try container.decode(String.self, forKey: .username)
            displayName = try container.decode(String.self, forKey: .displayName)
            profile_image_url = try container.decodeIfPresent(String.self, forKey: .profile_image_url)
            isPremium = try container.decodeIfPresent(Bool.self, forKey: .isPremium) ?? false
            friendRequestStatus = nil
        }
        
        init(id: String, username: String, displayName: String, profile_image_url: String?, isPremium: Bool) {
            self.id = id
            self.username = username
            self.displayName = displayName
            self.profile_image_url = profile_image_url
            self.isPremium = isPremium
            self.friendRequestStatus = nil
        }
        
        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(username, forKey: .username)
            try container.encode(displayName, forKey: .displayName)
            try container.encodeIfPresent(profile_image_url, forKey: .profile_image_url)
            try container.encode(isPremium, forKey: .isPremium)
        }
    }
}
