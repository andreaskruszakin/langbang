import Foundation

/// Lightweight UI model representing a vision group.
struct VisionGroup: Identifiable, Equatable {
    let id: UUID
    var name: String
    var emoji: String?

    init(id: UUID, name: String, emoji: String?) {
        self.id = id
        self.name = name
        self.emoji = emoji
    }
}

extension VisionGroup {
    init(dbModel: DBVisionGroup) {
        self.init(
            id: dbModel.id,
            name: dbModel.name,
            emoji: dbModel.emoji
        )
    }
}

