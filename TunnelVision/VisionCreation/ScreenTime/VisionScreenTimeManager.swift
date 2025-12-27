import Foundation
import FamilyControls

/// Type of blocked item in a vision
enum VisionBlockItemType: String, Codable {
    case app
    case category
}

/// Payload for storing/retrieving vision app blocks
struct VisionBlockPayload: Codable, Equatable {
    let visionGroupId: UUID
    let itemType: VisionBlockItemType
    /// Base64-encoded app/category tokens from FamilyActivitySelection
    let identifiers: [String]
    
    /// Decodes the identifiers back to raw Data for FamilyControls use
    var tokenData: [Data] {
        identifiers.compactMap { Data(base64Encoded: $0) }
    }
}

/// Helper to encode FamilyActivitySelection for database storage
enum FamilyActivityEncoder {
    /// Encodes a FamilyActivitySelection into VisionBlockPayloads
    static func encode(
        selection: FamilyActivitySelection,
        visionGroupId: UUID
    ) -> [VisionBlockPayload] {
        var payloads: [VisionBlockPayload] = []
        
        // Encode app tokens
        let appIdentifiers = selection.applicationTokens.compactMap { token -> String? in
            guard let data = try? JSONEncoder().encode(token) else { return nil }
            return data.base64EncodedString()
        }
        if !appIdentifiers.isEmpty {
            payloads.append(VisionBlockPayload(
                visionGroupId: visionGroupId,
                itemType: .app,
                identifiers: appIdentifiers
            ))
        }
        
        // Encode category tokens
        let categoryIdentifiers = selection.categoryTokens.compactMap { token -> String? in
            guard let data = try? JSONEncoder().encode(token) else { return nil }
            return data.base64EncodedString()
        }
        if !categoryIdentifiers.isEmpty {
            payloads.append(VisionBlockPayload(
                visionGroupId: visionGroupId,
                itemType: .category,
                identifiers: categoryIdentifiers
            ))
        }
        
        return payloads
    }
    
    /// Decodes VisionBlockPayloads back into app token Data arrays
    static func decodeAppTokens(from payloads: [VisionBlockPayload]) -> [Data] {
        payloads
            .filter { $0.itemType == .app }
            .flatMap { $0.tokenData }
    }
    
    /// Decodes VisionBlockPayloads back into category token Data arrays
    static func decodeCategoryTokens(from payloads: [VisionBlockPayload]) -> [Data] {
        payloads
            .filter { $0.itemType == .category }
            .flatMap { $0.tokenData }
    }
}

