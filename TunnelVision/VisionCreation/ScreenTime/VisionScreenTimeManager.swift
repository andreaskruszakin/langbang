import Foundation

/// Legacy Screen Time implementation removed. Kept as a thin value type so existing
/// Vision-related APIs that pass `VisionBlockPayload` continue to compile without
/// linking against FamilyControls/ManagedSettings.
enum VisionBlockItemType: String, Codable {
    case app
    case domain
}

struct VisionBlockPayload: Codable, Equatable {
    let visionGroupId: UUID
    let itemType: VisionBlockItemType
    let identifiers: [String]
}

