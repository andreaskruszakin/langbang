import Supabase
import Foundation

public final class SocialRepository: SocialRepositoryProtocol {
    private let client: SupabaseClient
    
    public init(client: SupabaseClient) {
        self.client = client
    }
    
    // MARK: - Friends
    
    public func fetchAcceptedFriends(userId: UUID) async throws -> [FriendshipRow] {
        let userIdStr = userId.uuidString.lowercased()
        
        // Outgoing: viewer is requester
        let outgoing = try await client
            .from("friends")
            .select("addressee_id")
            .eq("requester_id", value: userIdStr)
            .eq("status", value: "accepted")
            .execute()
        
        // Incoming: viewer is addressee
        let incoming = try await client
            .from("friends")
            .select("requester_id")
            .eq("addressee_id", value: userIdStr)
            .eq("status", value: "accepted")
            .execute()
            
        let decoder = JSONDecoder.tv()
        let outRows = try decoder.decode([FriendshipRow].self, from: outgoing.data)
        let inRows = try decoder.decode([FriendshipRow].self, from: incoming.data)
        
        return outRows + inRows
    }

    public func fetchFriendship(userId1: UUID, userId2: UUID) async throws -> DBFriend? {
        let uid1 = userId1.uuidString.lowercased()
        let uid2 = userId2.uuidString.lowercased()
        let response = try await client
            .from("friends")
            .select()
            .or("and(requester_id.eq.\(uid1),addressee_id.eq.\(uid2)),and(requester_id.eq.\(uid2),addressee_id.eq.\(uid1))")
            .execute()
            
        let rows = try JSONDecoder.tv().decode([DBFriend].self, from: response.data)
        return rows.first
    }

    public func deleteFriendship(id: UUID) async throws {
        _ = try await client
            .from("friends")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
    }

    public func insertFriendRequest(requesterId: UUID, addresseeId: UUID, status: String) async throws {
        let payload = [
            "requester_id": requesterId.uuidString.lowercased(),
            "addressee_id": addresseeId.uuidString.lowercased(),
            "status": status
        ]
        _ = try await client
            .from("friends")
            .insert(payload)
            .execute()
    }

    public func updateFriendshipStatus(id: UUID, status: String) async throws {
        _ = try await client
            .from("friends")
            .update(["status": status])
            .eq("id", value: id.uuidString)
            .execute()
    }

    public func updateFriendship(id: UUID, status: String, requesterId: UUID, addresseeId: UUID) async throws {
        let payload = [
            "status": status,
            "requester_id": requesterId.uuidString.lowercased(),
            "addressee_id": addresseeId.uuidString.lowercased()
        ]
        _ = try await client
            .from("friends")
            .update(payload)
            .eq("id", value: id.uuidString)
            .execute()
    }

    public func fetchPendingFriendRequests(userId: UUID) async throws -> [FriendRow] {
        let response = try await client
            .from("friends")
            .select()
            .eq("addressee_id", value: userId.uuidString.lowercased())
            .eq("status", value: "pending")
            .execute()
            
        return try JSONDecoder.tv().decode([FriendRow].self, from: response.data)
    }
}
