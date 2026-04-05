import Foundation
import Supabase

public final class RemoteUnlockRequestRepository: UnlockRequestRepositoryProtocol {
    private let client: SupabaseClient

    public init(client: SupabaseClient) {
        self.client = client
    }

    public func fetchIncomingRequests(approverId: UUID) async throws -> [UnlockRequestRow] {
        do {
            DBCallCounter.increment()
            let dtos: [UnlockRequestSelectDTO] = try await client
                .from("unlock_requests")
                .select()
                .eq("approver_id", value: approverId.uuidString.lowercased())
                .order("created_at", ascending: false)
                .execute()
                .value
            return dtos.map(LimitsMapper.toDomain)
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchOutgoingRequests(requesterId: UUID) async throws -> [UnlockRequestRow] {
        do {
            DBCallCounter.increment()
            let dtos: [UnlockRequestSelectDTO] = try await client
                .from("unlock_requests")
                .select()
                .eq("requester_id", value: requesterId.uuidString.lowercased())
                .order("created_at", ascending: false)
                .execute()
                .value
            return dtos.map(LimitsMapper.toDomain)
        } catch {
            throw error.asDomainError
        }
    }

    public func createUnlockRequest(requesterId: UUID, approverId: UUID, timeMinutes: Int, plea: String) async throws -> UnlockRequestRow {
        let insert = UnlockRequestInsertDTO(
            requesterId: requesterId,
            approverId: approverId,
            timeRequestedMinutes: timeMinutes,
            pleaMessage: plea
        )
        do {
            DBCallCounter.increment()
            let dto: UnlockRequestSelectDTO = try await client
                .from("unlock_requests")
                .insert(insert)
                .select()
                .single()
                .execute()
                .value
            return LimitsMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func respondToRequest(id: UUID, status: String, responseMessage: String?) async throws {
        let update = UnlockRequestUpdateDTO(status: status, responseMessage: responseMessage)
        do {
            DBCallCounter.increment()
            try await client
                .from("unlock_requests")
                .update(update)
                .eq("id", value: id.uuidString.lowercased())
                .execute()
        } catch {
            throw error.asDomainError
        }
    }
}
