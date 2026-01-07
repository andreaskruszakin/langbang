import Foundation
import Supabase

final class FriendsService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?

    init(client: SupabaseClient, getCurrentUserId: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }

    func searchUsers(query: String) async throws -> [SupabaseManager.UserSearchResult] {
        let response = try await client.from("user_profiles")
            .select("id, username, displayName, profile_image_url, is_premium")
            .ilike("username", pattern: "%\(query)%")
            .limit(20)
            .execute()
        let decoder = JSONDecoder.tv()
        var users = try decoder.decode([SupabaseManager.UserSearchResult].self, from: response.data)
        if let currentId = getCurrentUserId()?.uuidString {
            users = users.filter { $0.id != currentId }
        }
        return users
    }

    func sendFriendRequest(to addresseeId: UUID) async throws {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let currentUserIdString = currentUserId.uuidString.lowercased()
        let addresseeIdString = addresseeId.uuidString.lowercased()
        // delete old declined
        let existing = try await client.from("friends")
            .select("id,status")
            .or("and(requester_id.eq.\(currentUserIdString),addressee_id.eq.\(addresseeIdString)),and(requester_id.eq.\(addresseeIdString),addressee_id.eq.\(currentUserIdString))")
            .execute()
        if let arr = try? JSONSerialization.jsonObject(with: existing.data) as? [[String: Any]],
           let first = arr.first, let status = first["status"] as? String, status == "declined",
           let existingId = first["id"] as? String {
            _ = try await client.from("friends").delete().eq("id", value: existingId).execute()
        }
        let request = SupabaseManager.FriendRequest(
            id: nil,
            requester_id: currentUserId,
            addressee_id: addresseeId,
            status: "pending",
            created_at: nil
        )
        _ = try await client.from("friends").insert(request).execute()
    }

    func accept(requestId: UUID) async throws {
        _ = try await client.from("friends").update(["status": "accepted"]).eq("id", value: requestId.uuidString).execute()
    }

    func decline(requestId: UUID) async throws {
        _ = try await client.from("friends").update(["status": "declined"]).eq("id", value: requestId.uuidString).execute()
    }

    func remove(friendUserId: UUID) async throws {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let currentUserIdString = currentUserId.uuidString.lowercased()
        let friendUserIdString = friendUserId.uuidString.lowercased()
        _ = try await client.from("friends")
            .delete()
            .or("and(requester_id.eq.\(currentUserIdString),addressee_id.eq.\(friendUserIdString)),and(requester_id.eq.\(friendUserIdString),addressee_id.eq.\(currentUserIdString))")
            .execute()
    }
    
    // MARK: - Block User
    
    /// Blocks a user. This updates any existing friendship to "blocked" status
    /// or creates a new blocked relationship.
    func blockUser(_ blockedUserId: UUID) async throws {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let currentUserIdString = currentUserId.uuidString.lowercased()
        let blockedUserIdString = blockedUserId.uuidString.lowercased()
        
        // Check if there's an existing relationship
        let existing = try await client.from("friends")
            .select("id")
            .or("and(requester_id.eq.\(currentUserIdString),addressee_id.eq.\(blockedUserIdString)),and(requester_id.eq.\(blockedUserIdString),addressee_id.eq.\(currentUserIdString))")
            .execute()
        
        if let arr = try? JSONSerialization.jsonObject(with: existing.data) as? [[String: Any]],
           let first = arr.first,
           let existingId = first["id"] as? String {
            // Update existing relationship to blocked
            _ = try await client.from("friends")
                .update(["status": "blocked", "requester_id": currentUserIdString, "addressee_id": blockedUserIdString])
                .eq("id", value: existingId)
                .execute()
        } else {
            // Create new blocked relationship
            let blocked = SupabaseManager.FriendRequest(
                id: nil,
                requester_id: currentUserId,
                addressee_id: blockedUserId,
                status: "blocked",
                created_at: nil
            )
            _ = try await client.from("friends").insert(blocked).execute()
        }
    }
    
    // MARK: - Report User
    
    /// Reports a user for abusive behavior
    func reportUser(_ reportedUserId: UUID, reason: String, details: String? = nil) async throws {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        
        struct ReportPayload: Encodable {
            let reporter_id: String
            let reported_user_id: String
            let reason: String
            let details: String?
        }
        
        let payload = ReportPayload(
            reporter_id: currentUserId.uuidString.lowercased(),
            reported_user_id: reportedUserId.uuidString.lowercased(),
            reason: reason,
            details: details
        )
        
        _ = try await client.from("user_reports").insert(payload).execute()
    }
    
    // MARK: - Check Friendship Status
    
    /// Returns the friendship status with a user (nil if no relationship)
    func getFriendshipStatus(with userId: UUID) async throws -> String? {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let currentUserIdString = currentUserId.uuidString.lowercased()
        let userIdString = userId.uuidString.lowercased()
        
        let response = try await client.from("friends")
            .select("status")
            .or("and(requester_id.eq.\(currentUserIdString),addressee_id.eq.\(userIdString)),and(requester_id.eq.\(userIdString),addressee_id.eq.\(currentUserIdString))")
            .limit(1)
            .execute()
        
        if let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
           let first = arr.first,
           let status = first["status"] as? String {
            return status
        }
        return nil
    }

    func fetchFriends() async throws -> [SupabaseManager.UserSearchResult] {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let currentUserIdString = currentUserId.uuidString.lowercased()
        let friendships = try await client.from("friends")
            .select("id,requester_id,addressee_id,status,created_at")
            .or("and(requester_id.eq.\(currentUserIdString),status.eq.accepted),and(addressee_id.eq.\(currentUserIdString),status.eq.accepted)")
            .execute()
        let decoder = JSONDecoder.tv()
        let list = try decoder.decode([SupabaseManager.FriendRequest].self, from: friendships.data)
        let friendIds: [String] = list.compactMap { fr in
            if fr.requester_id == currentUserId { return fr.addressee_id.uuidString }
            if fr.addressee_id == currentUserId { return fr.requester_id.uuidString }
            return nil
        }
        if friendIds.isEmpty { return [] }
        let profiles = try await client.from("user_profiles")
            .select("id, username, displayName, profile_image_url, is_premium")
            .in("id", values: friendIds)
            .execute()
        var users = try decoder.decode([SupabaseManager.UserSearchResult].self, from: profiles.data)
        for i in 0..<users.count { users[i].friendRequestStatus = .accepted }
        return users
    }

    func fetchPendingRequestsWithDetails() async throws -> [(SupabaseManager.FriendRequest, SupabaseManager.UserSearchResult)] {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let currentUserIdString = currentUserId.uuidString.lowercased()
        let response = try await client.from("friends")
            .select("id,requester_id,addressee_id,status,created_at")
            .eq("addressee_id", value: currentUserIdString)
            .eq("status", value: "pending")
            .order("created_at", ascending: false)
            .execute()
        let decoder = JSONDecoder.tv()
        let requests = try decoder.decode([SupabaseManager.FriendRequest].self, from: response.data)
        if requests.isEmpty { return [] }
        let requesterIds = requests.map { $0.requester_id.uuidString }
        let usersResponse = try await client.from("user_profiles")
            .select("id, username, displayName, profile_image_url, is_premium")
            .in("id", values: requesterIds)
            .execute()
        let users = try decoder.decode([SupabaseManager.UserSearchResult].self, from: usersResponse.data)
        var result: [(SupabaseManager.FriendRequest, SupabaseManager.UserSearchResult)] = []
        for request in requests {
            if let user = users.first(where: { $0.id.lowercased() == request.requester_id.uuidString.lowercased() }) {
                result.append((request, user))
            }
        }
        return result
    }
}
