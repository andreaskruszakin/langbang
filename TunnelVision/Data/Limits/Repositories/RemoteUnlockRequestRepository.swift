import Foundation
import Supabase

public final class RemoteUnlockRequestRepository: UnlockRequestRepositoryProtocol {
    private struct NotificationResponseDTO: Decodable {
        let success: Bool
        let message: String?
    }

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

    public func createUnlockRequest(
        requesterId: UUID,
        approverId: UUID,
        requestedApplicationToken: String?,
        requestedCategoryToken: String?,
        timeMinutes: Int,
        plea: String
    ) async throws -> UnlockRequestRow {
        let insert = UnlockRequestInsertDTO(
            requesterId: requesterId,
            approverId: approverId,
            requestedApplicationToken: requestedApplicationToken,
            requestedCategoryToken: requestedCategoryToken,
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

    public func deleteRequest(id: UUID) async throws {
        do {
            DBCallCounter.increment()
            try await client
                .from("unlock_requests")
                .delete()
                .eq("id", value: id.uuidString.lowercased())
                .execute()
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

    public func sendNotification(requestId: UUID) async throws -> UnlockRequestNotificationDelivery {
        do {
            let payload: NotificationResponseDTO = try await client.functions.invoke(
                "sendUnlockRequestNotification",
                options: .init(body: ["unlock_request_id": requestId.uuidString.lowercased()])
            )
            return UnlockRequestNotificationDelivery(
                delivered: payload.success,
                message: payload.message
            )
        } catch FunctionsError.httpError(_, let data) {
            if let payload = try? JSONDecoder().decode(NotificationResponseDTO.self, from: data) {
                throw DomainError.backend(payload.message ?? "Request saved, but the notification could not be delivered right now.")
            }
            throw DomainError.backend("Request saved, but the notification could not be delivered right now.")
        } catch {
            throw error.asDomainError
        }
    }
}
