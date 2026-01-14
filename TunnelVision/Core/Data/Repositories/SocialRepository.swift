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
        
        // Outgoing: viewer is requester - select both IDs so logic in FriendsService works
        let outgoing = try await client
            .from("friends")
            .select("requester_id,addressee_id")
            .eq("requester_id", value: userIdStr)
            .eq("status", value: "accepted")
            .execute()
        
        // Incoming: viewer is addressee - select both IDs so logic in FriendsService works
        let incoming = try await client
            .from("friends")
            .select("requester_id,addressee_id")
            .eq("addressee_id", value: userIdStr)
            .eq("status", value: "accepted")
            .execute()
            
        let decoder = JSONDecoder.tv()
        let outRows = try decoder.decode([FriendshipRow].self, from: outgoing.data)
        let inRows = try decoder.decode([FriendshipRow].self, from: incoming.data)
        
        #if DEBUG
        print("👥 [SocialRepo] fetchAcceptedFriends for \(userIdStr)")
        print("   → outgoing: \(outRows.count) rows")
        for r in outRows { print("      req=\(r.requester_id?.uuidString ?? "nil") addr=\(r.addressee_id?.uuidString ?? "nil")") }
        print("   → incoming: \(inRows.count) rows")
        for r in inRows { print("      req=\(r.requester_id?.uuidString ?? "nil") addr=\(r.addressee_id?.uuidString ?? "nil")") }
        #endif
        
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
