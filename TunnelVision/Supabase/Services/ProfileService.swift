import Foundation
import Supabase
import UIKit
import CryptoKit

final class ProfileService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?

    init(client: SupabaseClient, getCurrentUserId: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }

    func fetchProfile(id: UUID) async throws -> UserProfile? {
        let res = try await client.from("user_profiles")
            .select()
            .eq("id", value: id.uuidString)
            .limit(1)
            .execute()
        // For backward compatibility reuse existing decoding in SupabaseManager
        // In future, create typed UserProfileRow and map.
        return try? JSONDecoder.tv().decode([UserProfile].self, from: res.data).first
    }

    func updateDisplayName(_ newDisplayName: String) async throws {
        guard let id = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        _ = try await client.from("user_profiles").update(["displayName": newDisplayName]).eq("id", value: id.uuidString).execute()
    }

    func updateUsername(_ newUsername: String) async throws {
        guard let id = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        _ = try await client.from("user_profiles").update(["username": newUsername]).eq("id", value: id.uuidString).execute()
    }

    func updateProfile(username: String, displayName: String) async throws {
        guard let id = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        _ = try await client.from("user_profiles")
            .update(["username": username, "displayName": displayName])
            .eq("id", value: id.uuidString)
            .execute()
    }

    func createProfile(username: String, displayName: String) async throws -> UserProfile {
        guard let id = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let createdAt = Date()
        let profile = UserProfile(
            id: id.uuidString,
            username: username,
            displayName: displayName,
            profileImageUrl: nil,
            createdAt: createdAt,
            stats: UserStats(activeVisions: 0, identities: 0)
        )
        _ = try await client.from("user_profiles").upsert(profile).execute()
        return profile
    }

    func uploadAvatar(_ imageData: Data, filePath: String) async throws -> URL {
        // Compute short content hash to version the filename (immutable-by-path)
        let hash = Insecure.SHA1.hash(data: imageData).prefix(5).map { String(format: "%02x", $0) }.joined()
        // Prefer JPEG for compatibility; WebP is handled by render at read time
        let versionedPath: String
        if let uid = getCurrentUserId()?.uuidString.lowercased() {
            versionedPath = "\(uid)/avatars/avatar_\(hash).jpg"
        } else {
            versionedPath = filePath
        }
        let cacheControl = "public, max-age=31536000, s-maxage=31536000, immutable"
        try await client.storage.from("profiles").upload(
            versionedPath,
            data: imageData,
            options: .init(cacheControl: cacheControl, contentType: "image/jpeg", upsert: true)
        )
        return try client.storage.from("profiles").getPublicURL(path: versionedPath)
    }

    func updateProfileImageURL(_ url: String) async throws {
        guard let id = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        _ = try await client.from("user_profiles")
            .update(["profile_image_url": url])
            .eq("id", value: id.uuidString)
            .execute()
    }

    // MARK: Username availability
    func isUsernameAvailable(_ username: String) async throws -> Bool {
        let res = try await client.from("user_profiles")
            .select("username")
            .eq("username", value: username)
            .execute()
        if res.data.isEmpty { return true }
        if let arr = try? JSONSerialization.jsonObject(with: res.data) as? [[String: Any]] {
            return arr.isEmpty
        }
        return true
    }

    // MARK: Profile status
    enum ProfileStatus { case complete, needsInfo }

    func profileStatus(for id: UUID) async throws -> ProfileStatus {
        let res = try await client.from("user_profiles")
            .select("id,username,displayName")
            .eq("id", value: id.uuidString)
            .limit(1)
            .execute()
        guard !res.data.isEmpty,
              let arr = try? JSONSerialization.jsonObject(with: res.data) as? [[String: Any]],
              let row = arr.first else {
            return .needsInfo
        }
        let username = (row["username"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = (row["displayName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let isDefaultUsername = (username?.lowercased().hasPrefix("user_") ?? true)
        let isDefaultDisplay: Bool = {
            guard let dn = displayName else { return true }
            let lowered = dn.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return lowered.isEmpty || lowered == "new user"
        }()
        let isComplete = (username?.isEmpty == false) && (displayName?.isEmpty == false) && !isDefaultUsername && !isDefaultDisplay
        return isComplete ? .complete : .needsInfo
    }
}


