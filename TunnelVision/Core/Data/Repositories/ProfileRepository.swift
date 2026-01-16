import Supabase
import Foundation

public final class ProfileRepository: ProfileRepositoryProtocol {
    private let client: SupabaseClient
    
    public init(client: SupabaseClient) {
        self.client = client
    }

    public func fetchProfile(id: UUID) async throws -> AppUser {
        let dto: PublicSchema.UserProfilesSelect = try await client
            .from("user_profiles")
            .select()
            .eq("id", value: id)
            .single()
            .execute()
            .value

        // Email comes from Auth, not user_profiles table
        let email = try? await client.auth.session.user.email
        return UserMapper.toDomain(dto, email: email ?? "")
    }

    public func fetchProfiles(ids: [UUID]) async throws -> [AppUser] {
        guard !ids.isEmpty else { return [] }
        let dtos: [PublicSchema.UserProfilesSelect] = try await client
            .from("user_profiles")
            .select()
            .in("id", values: ids.map { $0.supabaseString })
            .execute()
            .value

        return dtos.map { UserMapper.toDomain($0) }
    }

    public func fetchProfiles(query: String, limit: Int) async throws -> [AppUser] {
        let dtos: [PublicSchema.UserProfilesSelect] = try await client
            .from("user_profiles")
            .select()
            .or("username.ilike.%\(query)%,displayName.ilike.%\(query)%")
            .limit(limit)
            .execute()
            .value

        return dtos.map { UserMapper.toDomain($0) }
    }

    public func fetchCurrentProfile() async throws -> AppUser? {
        guard let userId = try? await client.auth.session.user.id else {
            return nil
        }

        let dto: PublicSchema.UserProfilesSelect = try await client
            .from("user_profiles")
            .select()
            .eq("id", value: userId)
            .single()
            .execute()
            .value

        let email = try? await client.auth.session.user.email
        return UserMapper.toDomain(dto, email: email ?? "")
    }

    public func createProfile(_ user: AppUser) async throws -> AppUser {
        let insert = PublicSchema.UserProfilesInsert(
            createdat: nil,
            displayname: user.displayName,
            id: user.id,
            isPremium: user.isPremium,
            phonenumber: user.phoneNumber,
            profileImageUrl: user.profileImageUrl,
            showHabitsOnPublicProfile: user.showHabitsOnPublicProfile,
            stats: UserMapper.mapStats(user.stats),
            username: user.username
        )

        let dto: PublicSchema.UserProfilesSelect = try await client
            .from("user_profiles")
            .insert(insert)
            .select()
            .single()
            .execute()
            .value

        return UserMapper.toDomain(dto, email: user.email)
    }

    public func updateProfile(_ user: AppUser) async throws -> AppUser {
        let update = PublicSchema.UserProfilesUpdate(
            createdat: nil,
            displayname: user.displayName,
            id: nil,
            isPremium: user.isPremium,
            phonenumber: user.phoneNumber,
            profileImageUrl: user.profileImageUrl,
            showHabitsOnPublicProfile: user.showHabitsOnPublicProfile,
            stats: UserMapper.mapStats(user.stats),
            username: user.username
        )

        let dto: PublicSchema.UserProfilesSelect = try await client
            .from("user_profiles")
            .update(update)
            .eq("id", value: user.id)
            .select()
            .single()
            .execute()
            .value

        return UserMapper.toDomain(dto, email: user.email)
    }

    public func updateProfileFields(
        id: UUID,
        username: String?,
        displayName: String?,
        profileImageUrl: String?,
        showHabitsOnPublicProfile: Bool?
    ) async throws -> AppUser {
        var payload: [String: AnyCodable] = [:]
        if let username { payload["username"] = AnyCodable(username) }
        if let displayName { payload["displayName"] = AnyCodable(displayName) }
        if let profileImageUrl { payload["profileImageUrl"] = AnyCodable(profileImageUrl) }
        if let showHabitsOnPublicProfile { payload["showHabitsOnPublicProfile"] = AnyCodable(showHabitsOnPublicProfile) }

        if payload.isEmpty {
            return try await fetchProfile(id: id)
        }

        let dto: PublicSchema.UserProfilesSelect = try await client
            .from("user_profiles")
            .update(payload)
            .eq("id", value: id)
            .select()
            .single()
            .execute()
            .value

        let email = try? await client.auth.session.user.email
        return UserMapper.toDomain(dto, email: email ?? "")
    }

    public func deleteProfile(id: UUID) async throws {
        try await client
            .from("user_profiles")
            .delete()
            .eq("id", value: id)
            .execute()
    }

    public func createUserReport(_ report: UserReport) async throws -> UserReport {
        let dto: PublicSchema.UserReportsSelect = try await client
            .from("user_reports")
            .insert(UserReportMapper.toInsertDTO(report))
            .select()
            .single()
            .execute()
            .value

        return UserReportMapper.toDomain(dto)
    }

    public func fetchUsernameAvailability(username: String) async throws -> Bool {
        let response = try await client
            .from("user_profiles")
            .select("username", head: true, count: .exact)
            .eq("username", value: username)
            .execute()
        return (response.count ?? 0) == 0
    }

    public func createProfileImage(path: String, data: Data, contentType: String, cacheControl: String) async throws {
        try await client.storage.from("profiles").upload(
            path,
            data: data,
            options: .init(cacheControl: cacheControl, contentType: contentType, upsert: true)
        )
    }

    public func fetchProfileImageURL(path: String) async throws -> URL {
        try client.storage.from("profiles").getPublicURL(path: path)
    }
}
