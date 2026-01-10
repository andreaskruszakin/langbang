import Foundation

public struct ActivityLikeRow: Codable {
    public let user_id: UUID
    public let created_at: Date
    public let post_id: UUID?
    public let posts: PostOwner
    public let user_profiles: ActorProfile

    public struct PostOwner: Codable {
        public let user_id: UUID
        public init(user_id: UUID) {
            self.user_id = user_id
        }
    }

    public struct ActorProfile: Codable {
        public let username: String
        public let displayName: String
        public let profile_image_url: String?
        public init(username: String, displayName: String, profile_image_url: String?) {
            self.username = username
            self.displayName = displayName
            self.profile_image_url = profile_image_url
        }
    }

    public init(user_id: UUID, created_at: Date, post_id: UUID?, posts: PostOwner, user_profiles: ActorProfile) {
        self.user_id = user_id
        self.created_at = created_at
        self.post_id = post_id
        self.posts = posts
        self.user_profiles = user_profiles
    }
}

public struct ActivityCommentRow: Codable {
    public let comment_text: String
    public let created_at: Date
    public let user_id: UUID
    public let post_id: UUID?
    public let posts: PostOwner
    public let user_profiles: ActorProfile

    public struct PostOwner: Codable {
        public let user_id: UUID
        public init(user_id: UUID) {
            self.user_id = user_id
        }
    }

    public struct ActorProfile: Codable {
        public let username: String
        public let displayName: String
        public let profile_image_url: String?
        public init(username: String, displayName: String, profile_image_url: String?) {
            self.username = username
            self.displayName = displayName
            self.profile_image_url = profile_image_url
        }
    }

    public init(comment_text: String, created_at: Date, user_id: UUID, post_id: UUID?, posts: PostOwner, user_profiles: ActorProfile) {
        self.comment_text = comment_text
        self.created_at = created_at
        self.user_id = user_id
        self.post_id = post_id
        self.posts = posts
        self.user_profiles = user_profiles
    }
}

public struct ActivityBoostRow: Codable {
    public let booster_id: UUID
    public let created_at: Date
    public let user_id: UUID
    public let user_profiles: ActorProfile

    public struct ActorProfile: Codable {
        public let id: UUID
        public let username: String
        public let displayName: String
        public let profile_image_url: String?
        public init(id: UUID, username: String, displayName: String, profile_image_url: String?) {
            self.id = id
            self.username = username
            self.displayName = displayName
            self.profile_image_url = profile_image_url
        }
    }

    public init(booster_id: UUID, created_at: Date, user_id: UUID, user_profiles: ActorProfile) {
        self.booster_id = booster_id
        self.created_at = created_at
        self.user_id = user_id
        self.user_profiles = user_profiles
    }
}
