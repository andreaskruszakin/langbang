import Foundation
import SwiftUI

// MARK: - Vision Feed UI Models

struct VisionFeedEntry: Identifiable, Hashable {
    struct User: Hashable {
        let id: UUID
        let username: String
        let displayName: String
        let avatarURL: String?
    }

    struct Vision: Hashable {
        let id: UUID
        let name: String
        let emoji: String?
    }

    let id: String // composite: userId + visionId + dateKey
    let user: User
    let vision: Vision
    let visionGroupId: UUID
    let dateKey: String // yyyy-MM-dd
    let captureId: UUID?
    var panels: [HabitPanel]
    var hasIncomplete: Bool
    var boostCount: Int
    var hasBoosted: Bool
    var lastEventAt: Date
    var isLiked: Bool
    var likeCount: Int
    var latestPostId: UUID?
}

struct HabitPanel: Identifiable, Hashable {
    let id: String // habitId or postId
    let habitId: UUID
    let habitName: String
    let backURL: String
    let frontURL: String?
    let createdAt: Date
}

// MARK: - Mapping Helpers

enum VisionFeedMapping {
    static func dateKey(from date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}


