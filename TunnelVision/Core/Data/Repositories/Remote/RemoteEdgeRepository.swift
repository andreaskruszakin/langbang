import Supabase
import Foundation

public final class RemoteEdgeRepository: EdgeRepositoryProtocol {
    private let client: SupabaseClient
    
    public init(client: SupabaseClient) {
        self.client = client
    }

    public func fetchPercentileRank(userId: UUID) async throws -> Int? {
        do {
            let response = try await client
                .rpc("get_user_percentile", params: ["p_user_id": userId.uuidString.lowercased()])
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
