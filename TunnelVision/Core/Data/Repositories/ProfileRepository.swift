import Supabase
import Foundation

public final class ProfileRepository: ProfileRepositoryProtocol {
    private let client: SupabaseClient
    
    public init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - Profiles
    public func fetchUserProfile(id: UUID) async throws -> UserProfileRow {
        let response = try await client
            .from("user_profiles")
            .select("id,username,displayName,profile_image_url")
            .eq("id", value: id.uuidString.lowercased())
            .single()
            .execute()
        
        return try JSONDecoder.tv().decode(UserProfileRow.self, from: response.data)
    }

    public func fetchUserProfiles(ids: [UUID]) async throws -> [UserProfileRow] {
        guard !ids.isEmpty else { return [] }
        let response = try await client
            .from("user_profiles")
            .select("id,username,displayName,profile_image_url")
            .in("id", values: ids.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([UserProfileRow].self, from: response.data)
    }

    public func fetchFullProfiles(ids: [UUID]) async throws -> [UserProfileRow] {
        guard !ids.isEmpty else { return [] }
        let response = try await client
            .from("user_profiles")
            .select("id,username,displayName,profile_image_url,createdAt,stats,show_habits_on_public_profile,is_premium")
            .in("id", values: ids.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([UserProfileRow].self, from: response.data)
    }


    public func updateProfileDisplayName(userId: UUID, displayName: String) async throws {
        _ = try await client
            .from("user_profiles")
            .update(["displayName": displayName])
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func updateProfileUsername(userId: UUID, username: String) async throws {
        _ = try await client
            .from("user_profiles")
            .update(["username": username])
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func updateProfile(userId: UUID, username: String, displayName: String) async throws {
        _ = try await client
            .from("user_profiles")
            .update(["username": username, "displayName": displayName])
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
    }


    public func insertProfile(userId: UUID, username: String, displayName: String) async throws {
        _ = try await client
            .from("user_profiles")
            .insert([
                "id": userId.uuidString.lowercased(),
                "username": username,
                "displayName": displayName
            ])
            .execute()
    }

    public func updateProfileImageUrl(userId: UUID, url: String) async throws {
        _ = try await client
            .from("user_profiles")
            .update(["profile_image_url": url])
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func checkProfileExists(userId: UUID) async throws -> Bool {
        let response = try await client
            .from("user_profiles")
            .select("id", head: true, count: .exact)
            .eq("id", value: userId.uuidString.lowercased())
            .limit(1)
            .execute()
        return (response.count ?? 0) > 0
    }

    public func checkUsernameAvailable(username: String) async throws -> Bool {
        let response = try await client
            .from("user_profiles")
            .select("username", head: true, count: .exact)
            .eq("username", value: username)
            .execute()
        return (response.count ?? 0) == 0
    }


    public func uploadProfileImage(path: String, data: Data, contentType: String, cacheControl: String) async throws {
        try await client.storage.from("profiles").upload(
            path,
            data: data,
            options: .init(cacheControl: cacheControl, contentType: contentType, upsert: true)
        )
    }

    public func getProfileImageURL(path: String) async throws -> URL {
        try client.storage.from("profiles").getPublicURL(path: path)
    }


    public func fetchProfileLite(userId: UUID) async throws -> UserProfileRow? {
        let response = try await client
            .from("user_profiles")
            .select("id,username,displayName")
            .eq("id", value: userId.uuidString.lowercased())
            .limit(1)
            .execute()
            
        let rows = try JSONDecoder.tv().decode([UserProfileRow].self, from: response.data)
        return rows.first
    }

    public func fetchProfilesExtended(ids: [UUID]) async throws -> [UserProfileRow] {
        return try await fetchFullProfiles(ids: ids)
    }

    public func updateProfileInfo(userId: UUID, username: String, displayName: String) async throws {
        try await updateProfile(userId: userId, username: username, displayName: displayName)
    }

    public func updatePremiumStatus(userId: UUID, isPremium: Bool) async throws {
        try await client
            .from("user_profiles")
            .update(["is_premium": isPremium])
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func searchProfiles(query: String, limit: Int) async throws -> [UserProfileRow] {
        let response = try await client
            .from("user_profiles")
            .select()
            .or("username.ilike.%\(query)%,displayName.ilike.%\(query)%")
            .limit(limit)
            .execute()
            
        return try JSONDecoder.tv().decode([UserProfileRow].self, from: response.data)
    }

    public func fetchUserStats(userId: UUID) async throws -> UserStats? {
        let response = try await client
            .from("user_profiles")
            .select("stats")
            .eq("id", value: userId.uuidString.lowercased())
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(UserStats.self, from: response.data)
    }

    public func updateUserStats(userId: UUID, stats: UserStats) async throws {
        _ = try await client
            .from("user_profiles")
            .update(["stats": stats])
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func createReport(reporterId: UUID, reportedUserId: UUID, reason: String, details: String?) async throws {
        struct ReportInsert: Encodable {
            let reporter_id: String
            let reported_user_id: String
            let reason: String
            let details: String?
        }
        let payload = ReportInsert(
            reporter_id: reporterId.uuidString.lowercased(),
            reported_user_id: reportedUserId.uuidString.lowercased(),
            reason: reason,
            details: details
        )
        _ = try await client
            .from("user_reports")
            .insert(payload)
            .execute()
    }

    public func fetchLeaderboardProfiles(userIds: [UUID]) async throws -> [LeaderboardProfileRow] {
        let response = try await client
            .from("user_profiles")
            .select("id, username, profile_image_url, stats, is_premium")
            .in("id", values: userIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([LeaderboardProfileRow].self, from: response.data)
    }

    public func updateProfileShowHabits(userId: UUID, show: Bool) async throws {
        _ = try await client
            .from("user_profiles")
            .update(["show_habits_on_public_profile": show])
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
    }

}
