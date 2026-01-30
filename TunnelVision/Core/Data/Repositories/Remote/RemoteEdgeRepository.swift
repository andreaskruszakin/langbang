import Supabase
import Foundation

public final class RemoteEdgeRepository: EdgeRepositoryProtocol {
    private let client: SupabaseClient
    
    public init(client: SupabaseClient) {
        self.client = client
    }

    // Legacy Below

    public func callStartCAS(
        habitId: UUID,
        dayKey: String,
        startAt: String,
        ifMatch: Date
    ) async throws -> String {
        struct Params: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_start_at: String
            let p_if_match: String
        }
        let params = Params(
            p_habit_id: habitId.supabaseString,
            p_day_key: dayKey,
            p_start_at: startAt,
            p_if_match: AppFormatters.iso8601.string(from: ifMatch)
        )
        do {
            let res = try await client.rpc("start_habit_occurrence_cas", params: params).execute()
            return parseRpcResult(res.data)
        } catch {
            throw error.asServiceError
        }
    }

    public func callProgressCAS(
        habitId: UUID,
        dayKey: String,
        value: Double,
        unit: String,
        completed: Bool,
        ifMatch: Date
    ) async throws -> String {
        struct Params: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_value: Double
            let p_unit: String
            let p_completed: Bool
            let p_if_match: String
        }
        let params = Params(
            p_habit_id: habitId.supabaseString,
            p_day_key: dayKey,
            p_value: value,
            p_unit: unit,
            p_completed: completed,
            p_if_match: AppFormatters.iso8601.string(from: ifMatch)
        )
        do {
            let res = try await client.rpc("upsert_habit_progress_cas", params: params).execute()
            return parseRpcResult(res.data)
        } catch {
            throw error.asServiceError
        }
    }

    public func callUncompleteCAS(
        habitId: UUID,
        dayKey: String,
        ifMatch: Date
    ) async throws -> String {
        struct Params: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_if_match: String
        }
        let params = Params(
            p_habit_id: habitId.supabaseString,
            p_day_key: dayKey,
            p_if_match: AppFormatters.iso8601.string(from: ifMatch)
        )
        do {
            let res = try await client.rpc("uncomplete_habit_cas", params: params).execute()
            return parseRpcResult(res.data)
        } catch {
            throw error.asServiceError
        }
    }

    private func parseRpcResult(_ data: Data) -> String {
        if let str = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .init(charactersIn: "\"")) {
            return str
        }
        return "ok"
    }

    public func fetchPercentileRank(userId: UUID) async throws -> Int? {
        do {
            let response = try await client
                .rpc("get_user_percentile", params: ["p_user_id": userId.supabaseString])
                .execute()
            
            struct PercentileResponse: Decodable {
                let percentileRank: Int?
                enum CodingKeys: String, CodingKey {
                    case percentileRank = "percentileRank"
                }
            }
            
            let result = try JSONDecoder().decode(PercentileResponse.self, from: response.data)
            return result.percentileRank
        } catch {
            throw error.asServiceError
        }
    }

}
