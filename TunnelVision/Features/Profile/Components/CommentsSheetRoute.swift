import Foundation

struct CommentsSheetRoute: Identifiable, Equatable {
    let id = UUID()
    let entry: VisionFeedEntry

    static func == (lhs: CommentsSheetRoute, rhs: CommentsSheetRoute) -> Bool {
        lhs.entry.id == rhs.entry.id && lhs.entry.latestPostId == rhs.entry.latestPostId
    }
}

