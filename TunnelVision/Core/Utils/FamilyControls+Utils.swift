import Foundation
import FamilyControls
import ManagedSettings

// MARK: - Shared Types

/// Type of blocked item (app or category)
public enum BlockItemType: String, Codable, Sendable {
    case app
    case category
}

/// Payload for storing/retrieving habit-level app blocks
public struct HabitBlockPayload: Codable, Equatable, Sendable {
    public let habitId: UUID
    public let itemType: BlockItemType
    /// Base64-encoded app/category tokens
    public let identifiers: [String]
    
    public init(habitId: UUID, itemType: BlockItemType, identifiers: [String]) {
        self.habitId = habitId
        self.itemType = itemType
        self.identifiers = identifiers
    }
    
    /// Decodes the identifiers back to raw Data
    public var tokenData: [Data] {
        identifiers.compactMap { Data(base64Encoded: $0) }
    }
}

// MARK: - FamilyActivity Utilities

public enum FamilyActivityUtils {
    private static let encoder = JSONEncoder()
    private static let decoder = JSONDecoder()
    
    /// Encodes a FamilyActivitySelection into HabitBlockPayloads for database storage
    public static func encodeSelection(_ selection: FamilyActivitySelection, for habitId: UUID) -> [HabitBlockPayload] {
        var payloads: [HabitBlockPayload] = []
        
        let apps = selection.applicationTokens.compactMap { try? encoder.encode($0).base64EncodedString() }
        if !apps.isEmpty {
            payloads.append(HabitBlockPayload(habitId: habitId, itemType: .app, identifiers: apps))
        }
        
        let categories = selection.categoryTokens.compactMap { try? encoder.encode($0).base64EncodedString() }
        if !categories.isEmpty {
            payloads.append(HabitBlockPayload(habitId: habitId, itemType: .category, identifiers: categories))
        }
        
        return payloads
    }
    
    /// Decodes a list of base64 strings into ApplicationTokens
    public static func decodeAppTokens(from base64Strings: [String]) -> Set<ApplicationToken> {
        Set(base64Strings.compactMap { base64 in
            guard let data = Data(base64Encoded: base64) else { return nil }
            return try? decoder.decode(ApplicationToken.self, from: data)
        })
    }
    
    /// Decodes a list of base64 strings into ActivityCategoryTokens
    public static func decodeCategoryTokens(from base64Strings: [String]) -> Set<ActivityCategoryToken> {
        Set(base64Strings.compactMap { base64 in
            guard let data = Data(base64Encoded: base64) else { return nil }
            return try? decoder.decode(ActivityCategoryToken.self, from: data)
        })
    }
    
    /// Decodes raw Data blobs into ApplicationTokens
    public static func decodeAppTokens(from dataBlobs: [Data]) -> Set<ApplicationToken> {
        Set(dataBlobs.compactMap { try? decoder.decode(ApplicationToken.self, from: $0) })
    }
    
    /// Decodes raw Data blobs into ActivityCategoryTokens
    public static func decodeCategoryTokens(from dataBlobs: [Data]) -> Set<ActivityCategoryToken> {
        Set(dataBlobs.compactMap { try? decoder.decode(ActivityCategoryToken.self, from: $0) })
    }

    /// Decodes HabitBlockPayloads back into app token Data arrays
    public static func decodeAppTokens(from payloads: [HabitBlockPayload]) -> [Data] {
        payloads
            .filter { $0.itemType == .app }
            .flatMap { $0.tokenData }
    }
    
    /// Decodes HabitBlockPayloads back into category token Data arrays
    public static func decodeCategoryTokens(from payloads: [HabitBlockPayload]) -> [Data] {
        payloads
            .filter { $0.itemType == .category }
            .flatMap { $0.tokenData }
    }
}
