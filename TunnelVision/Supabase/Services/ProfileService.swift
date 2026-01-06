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
        #if DEBUG
        print("📌 [ProfileService] fetchProfile requested for id=\(id.uuidString.lowercased())")
        #endif
        return try await fetchProfiles(ids: [id]).first
    }

    func fetchProfiles(ids: [UUID]) async throws -> [UserProfile] {
        try await fetchProfiles(idStrings: ids.map { $0.uuidString })
    }

    func fetchProfiles(idStrings: [String]) async throws -> [UserProfile] {
        let trimmed = idStrings.map { $0.lowercased() }.filter { !$0.isEmpty }
        guard !trimmed.isEmpty else { return [] }
        let res = try await client.from("user_profiles")
            .select("id,username,displayName,profile_image_url,createdAt,stats,show_habits_on_public_profile,is_premium")
            .in("id", values: trimmed)
            .execute()
#if DEBUG
        if let json = String(data: res.data, encoding: .utf8) {
            print("[ProfileService] fetchProfiles raw=\(json)")
        }
#endif
        let rows = try JSONDecoder.tv().decode([ProfileRow].self, from: res.data)
#if DEBUG
        rows.forEach { row in
            print("[ProfileService] row id=\(row.id) username=\(row.username) displayName=\(row.displayName)")
        }
#endif
        return rows.map { $0.toUserProfile() }
    }

    func updateDisplayName(_ newDisplayName: String) async throws {
        let authUserId = client.auth.currentUser?.id ?? getCurrentUserId()
        guard let id = authUserId else { throw ServiceError.notAuthenticated }
        _ = try await client.from("user_profiles")
            .update(["displayName": newDisplayName])
            .eq("id", value: id.uuidString)
            .execute()
    }

    func updateUsername(_ newUsername: String) async throws {
        guard let id = client.auth.currentUser?.id ?? getCurrentUserId() else { throw ServiceError.notAuthenticated }
        _ = try await client
            .from("user_profiles")
            .update(["username": newUsername])
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }

    func updateProfile(username: String, displayName: String) async throws {
        guard let id = client.auth.currentUser?.id ?? getCurrentUserId() else { throw ServiceError.notAuthenticated }
        _ = try await client.from("user_profiles")
            .update(["username": username, "displayName": displayName])
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }
    
    func updateShowHabitsOnPublicProfile(_ show: Bool) async throws {
        guard let id = client.auth.currentUser?.id ?? getCurrentUserId() else { throw ServiceError.notAuthenticated }
        _ = try await client.from("user_profiles")
            .update(["show_habits_on_public_profile": show])
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }

    func upsertProfile(username: String, displayName: String) async throws -> UserProfile {
        guard let uid = client.auth.currentUser?.id ?? getCurrentUserId() else {
            throw ServiceError.notAuthenticated
        }

        let userId = uid.uuidString.lowercased()
        let exists = try await hasProfile(for: userId)

        if exists {
            _ = try await client
                .from("user_profiles")
                .update([
                    "username": username,
                    "displayName": displayName
                ])
                .eq("id", value: userId)
                .execute()
        } else {
            _ = try await client
                .from("user_profiles")
                .insert([
                    "id": userId,
                    "username": username,
                    "displayName": displayName
                ])
                .execute()
        }

        return UserProfile(
            id: userId,
            username: username,
            displayName: displayName,
            profileImageUrl: nil,
            createdAt: Date(),
            stats: UserStats(activeVisions: 0, identities: 0),
            showHabitsOnPublicProfile: true
        )
    }

    private func hasProfile(for userId: String) async throws -> Bool {
        let response = try await client
            .from("user_profiles")
            .select("id")
            .eq("id", value: userId)
            .limit(1)
            .execute()
        return !response.data.isEmpty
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
        #if DEBUG
        print("[ProfileService] updateProfileImageURL id=\(id.uuidString.lowercased()) url=\(url)")
        #endif
        _ = try await client.from("user_profiles")
            .update(["profile_image_url": url])
            .eq("id", value: id.uuidString.lowercased())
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

private extension ProfileService {
    struct ProfileRow: Decodable {
        let id: String
        let username: String
        let displayName: String
        let profile_image_url: String?
        let createdAt: Date?
        let stats: UserStats?
        let show_habits_on_public_profile: Bool?
        let is_premium: Bool?

        func toUserProfile() -> UserProfile {
            return UserProfile(
                id: id,
                username: username.trimmingCharacters(in: .whitespacesAndNewlines),
                displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines),
                profileImageUrl: profile_image_url,
                createdAt: createdAt ?? Date(),
                stats: stats ?? UserStats(),
                showHabitsOnPublicProfile: show_habits_on_public_profile ?? true,
                isPremium: is_premium ?? false
            )
        }
    }
}


