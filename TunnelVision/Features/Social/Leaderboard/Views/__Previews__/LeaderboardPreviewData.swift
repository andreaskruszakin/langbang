import Foundation

enum LeaderboardPreviewData {
    static let entries: [LeaderboardEntry] = [
        .init(username: "me", avatarURL: URL(string: "https://picsum.photos/seed/me/200"), streaks: 33, habitsDone: 120, rank: 1),
        .init(username: "marcomargittai", avatarURL: URL(string: "https://picsum.photos/seed/a/200"), streaks: 32, habitsDone: 140, rank: 2),
        .init(username: "mikekacson", avatarURL: URL(string: "https://picsum.photos/seed/b/200"), streaks: 24, habitsDone: 90, rank: 3),
        .init(username: "imanali", avatarURL: URL(string: "https://picsum.photos/seed/c/200"), streaks: 21, habitsDone: 60, rank: 4)
    ]
}


