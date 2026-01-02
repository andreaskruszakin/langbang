import Foundation
import FamilyControls

// MARK: - Shared Types

/// Type of blocked item (app or category)
enum BlockItemType: String, Codable {
    case app
    case category
}

/// Legacy alias for backward compatibility
typealias VisionBlockItemType = BlockItemType

// MARK: - Habit Block Payload (NEW - per-habit app blocking)

/// Payload for storing/retrieving habit-level app blocks
struct HabitBlockPayload: Codable, Equatable {
    let habitId: UUID
    let itemType: BlockItemType
    /// Base64-encoded app/category tokens from FamilyActivitySelection
    let identifiers: [String]
    
    /// Decodes the identifiers back to raw Data for FamilyControls use
    var tokenData: [Data] {
        identifiers.compactMap { Data(base64Encoded: $0) }
    }
}

// MARK: - Vision Block Payload (Legacy - kept for backward compatibility)

/// Payload for storing/retrieving vision app blocks (legacy)
struct VisionBlockPayload: Codable, Equatable {
    let visionGroupId: UUID
    let itemType: BlockItemType
    /// Base64-encoded app/category tokens from FamilyActivitySelection
    let identifiers: [String]
    
    /// Decodes the identifiers back to raw Data for FamilyControls use
    var tokenData: [Data] {
        identifiers.compactMap { Data(base64Encoded: $0) }
    }
}

// MARK: - FamilyActivity Encoder

/// Helper to encode FamilyActivitySelection for database storage
enum FamilyActivityEncoder {
    
    // MARK: - Habit-Level Encoding (NEW)
    
    /// Encodes a FamilyActivitySelection into HabitBlockPayloads
    static func encodeForHabit(
        selection: FamilyActivitySelection,
        habitId: UUID
    ) -> [HabitBlockPayload] {
        var payloads: [HabitBlockPayload] = []
        
        // Encode app tokens
        let appIdentifiers = selection.applicationTokens.compactMap { token -> String? in
            guard let data = try? JSONEncoder().encode(token) else { return nil }
            return data.base64EncodedString()
        }
        if !appIdentifiers.isEmpty {
            payloads.append(HabitBlockPayload(
                habitId: habitId,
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
            payloads.append(HabitBlockPayload(
                habitId: habitId,
                itemType: .category,
                identifiers: categoryIdentifiers
            ))
        }
        
        return payloads
    }
    
    /// Decodes HabitBlockPayloads back into app token Data arrays
    static func decodeAppTokens(from payloads: [HabitBlockPayload]) -> [Data] {
        payloads
            .filter { $0.itemType == .app }
            .flatMap { $0.tokenData }
    }
    
    /// Decodes HabitBlockPayloads back into category token Data arrays
    static func decodeCategoryTokens(from payloads: [HabitBlockPayload]) -> [Data] {
        payloads
            .filter { $0.itemType == .category }
            .flatMap { $0.tokenData }
    }
    
    // MARK: - Vision-Level Encoding (Legacy)
    
    /// Encodes a FamilyActivitySelection into VisionBlockPayloads (legacy)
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
    
    /// Decodes VisionBlockPayloads back into app token Data arrays (legacy)
    static func decodeAppTokens(from payloads: [VisionBlockPayload]) -> [Data] {
        payloads
            .filter { $0.itemType == .app }
            .flatMap { $0.tokenData }
    }
    
    /// Decodes VisionBlockPayloads back into category token Data arrays (legacy)
    static func decodeCategoryTokens(from payloads: [VisionBlockPayload]) -> [Data] {
        payloads
            .filter { $0.itemType == .category }
            .flatMap { $0.tokenData }
    }
}

