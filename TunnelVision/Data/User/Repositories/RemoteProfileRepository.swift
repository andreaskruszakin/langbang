import Supabase
import Foundation

public final class RemoteProfileRepository: ProfileRepositoryProtocol {
    private let client: SupabaseClient
    
    public init(client: SupabaseClient) {
        self.client = client
    }

    public func fetchProfile(id: UUID) async throws -> AppUser {
        do {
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
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchProfiles(ids: [UUID]) async throws -> [AppUser] {
        guard !ids.isEmpty else { return [] }
        do {
            let dtos: [PublicSchema.UserProfilesSelect] = try await client
                .from("user_profiles")
                .select()
                .in("id", values: ids.map { $0.uuidString.lowercased() })
                .execute()
                .value

            return dtos.map { UserMapper.toDomain($0) }
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchProfiles(query: String, limit: Int) async throws -> [AppUser] {
        do {
            let dtos: [PublicSchema.UserProfilesSelect] = try await client
                .from("user_profiles")
                .select()
                .or("username.ilike.%\(query)%,displayName.ilike.%\(query)%")
                .limit(limit)
                .execute()
                .value

            return dtos.map { UserMapper.toDomain($0) }
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchCurrentProfile() async throws -> AppUser? {
        guard let userId = try? await client.auth.session.user.id else {
            return nil
        }

        do {
            let dto: PublicSchema.UserProfilesSelect = try await client
                .from("user_profiles")
                .select()
                .eq("id", value: userId)
                .single()
                .execute()
                .value

            let email = try? await client.auth.session.user.email
            return UserMapper.toDomain(dto, email: email ?? "")
        } catch {
            // If fetching current profile fails, it might just mean they aren't logged in correctly or profile missing
            return nil
        }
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

        do {
            let dto: PublicSchema.UserProfilesSelect = try await client
                .from("user_profiles")
                .insert(insert)
                .select()
                .single()
                .execute()
                .value

            return UserMapper.toDomain(dto, email: user.email)
        } catch {
            throw error.asDomainError
        }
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

        do {
            let dto: PublicSchema.UserProfilesSelect = try await client
                .from("user_profiles")
                .update(update)
                .eq("id", value: user.id)
                .select()
                .single()
                .execute()
                .value

            return UserMapper.toDomain(dto, email: user.email)
        } catch {
            throw error.asDomainError
        }
    }

    public func updateProfileFields(
        id: UUID,
        username: String?,
        displayName: String?,
        profileImageUrl: String?,
        showHabitsOnPublicProfile: Bool?
    ) async throws -> AppUser {
        if username == nil, displayName == nil, profileImageUrl == nil, showHabitsOnPublicProfile == nil {
            return try await fetchProfile(id: id)
        }

        let update = PublicSchema.UserProfilesUpdate(
            createdat: nil,
            displayname: displayName,
            id: nil,
            isPremium: nil,
            phonenumber: nil,
            profileImageUrl: profileImageUrl,
            showHabitsOnPublicProfile: showHabitsOnPublicProfile,
            stats: nil,
            username: username
        )

        do {
            let dto: PublicSchema.UserProfilesSelect = try await client
                .from("user_profiles")
                .update(update)
                .eq("id", value: id)
                .select()
                .single()
                .execute()
                .value

            let email = try? await client.auth.session.user.email
            return UserMapper.toDomain(dto, email: email ?? "")
        } catch {
            throw error.asDomainError
        }
    }

    public func deleteProfile(id: UUID) async throws {
        do {
            try await client
                .from("user_profiles")
                .delete()
                .eq("id", value: id)
                .execute()
        } catch {
            throw error.asDomainError
        }
    }

    public func createUserReport(_ report: UserReport) async throws -> UserReport {
        do {
            let dto: PublicSchema.UserReportsSelect = try await client
                .from("user_reports")
                .insert(UserReportMapper.toInsertDTO(report))
                .select()
                .single()
                .execute()
                .value

            return UserReportMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchUsernameAvailability(username: String) async throws -> Bool {
        do {
            let response = try await client
                .from("user_profiles")
                .select("username", head: true, count: .exact)
                .eq("username", value: username)
                .execute()
            return (response.count ?? 0) == 0
        } catch {
            throw error.asDomainError
        }
    }

    public func createProfileImage(path: String, data: Data, contentType: String, cacheControl: String) async throws {
        do {
            try await client.storage.from("profiles").upload(
                path,
                data: data,
                options: .init(cacheControl: cacheControl, contentType: contentType, upsert: true)
            )
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchProfileImageURL(path: String) async throws -> URL {
        do {
            return try client.storage.from("profiles").getPublicURL(path: path)
        } catch {
            throw error.asDomainError
        }
    }
}
