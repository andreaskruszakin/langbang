import Foundation

public struct BoostRow: Codable {
    public let booster_id: UUID
    public init(booster_id: UUID) {
        self.booster_id = booster_id
    }
}

public struct HabitPartialRow: Codable {
    public let id: UUID
    public let vision_group_id: UUID?
    public init(id: UUID, vision_group_id: UUID?) {
        self.id = id
        self.vision_group_id = vision_group_id
    }
}
