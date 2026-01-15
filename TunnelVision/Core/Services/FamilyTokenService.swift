import Foundation
import FamilyControls
import ManagedSettings

/// Service for encoding and decoding FamilyControls tokens (Application, Category).
public final class FamilyTokenService {
    public static let shared = FamilyTokenService()
    
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()
    
    private init() {}
    
    /// Decodes a list of base64 strings into a Set of ApplicationTokens
    public func decodeAppTokens(from base64Strings: [String]) -> Set<ApplicationToken> {
        var tokens = Set<ApplicationToken>()
        for base64 in base64Strings {
            guard let data = Data(base64Encoded: base64),
                  let token = try? decoder.decode(ApplicationToken.self, from: data) else {
                continue
            }
            tokens.insert(token)
        }
        return tokens
    }
    
    /// Decodes a list of base64 strings into a Set of ActivityCategoryTokens
    public func decodeCategoryTokens(from base64Strings: [String]) -> Set<ActivityCategoryToken> {
        var tokens = Set<ActivityCategoryToken>()
        for base64 in base64Strings {
            guard let data = Data(base64Encoded: base64),
                  let token = try? decoder.decode(ActivityCategoryToken.self, from: data) else {
                continue
            }
            tokens.insert(token)
        }
        return tokens
    }
    
    /// Decodes raw Data blobs (from HabitBlockPayload) into tokens
    public func decodeAppTokens(from dataBlobs: [Data]) -> Set<ApplicationToken> {
        var tokens = Set<ApplicationToken>()
        for data in dataBlobs {
            if let token = try? decoder.decode(ApplicationToken.self, from: data) {
                tokens.insert(token)
            }
        }
        return tokens
    }
    
    public func decodeCategoryTokens(from dataBlobs: [Data]) -> Set<ActivityCategoryToken> {
        var tokens = Set<ActivityCategoryToken>()
        for data in dataBlobs {
            if let token = try? decoder.decode(ActivityCategoryToken.self, from: data) {
                tokens.insert(token)
            }
        }
        return tokens
    }
}
