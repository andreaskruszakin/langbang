import Foundation
import Supabase

public final class RemoteReferralRepository: ReferralRepositoryProtocol {
    private let client: SupabaseClient

    public init(client: SupabaseClient) {
        self.client = client
    }

    public func fetchSummary() async throws -> ReferralSummary {
        do {
            let response = try await client
                .rpc("get_referral_summary")
                .execute()

            struct SummaryRow: Decodable {
                let referralCode: String
                let referralCount: Int
                let referralGoal: Int
                let offerCode: String?

                enum CodingKeys: String, CodingKey {
                    case referralCode = "referral_code"
                    case referralCount = "referral_count"
                    case referralGoal = "referral_goal"
                    case offerCode = "offer_code"
                }
            }

            let rows = try JSONDecoder.tv().decode([SummaryRow].self, from: response.data)
            guard let row = rows.first else {
                throw DomainError.backend("Referral summary unavailable.")
            }

            return ReferralSummary(
                code: row.referralCode,
                count: row.referralCount,
                goal: row.referralGoal,
                offerCode: row.offerCode
            )
        } catch {
            throw error.asDomainError
        }
    }

    public func lookupUserId(byReferralCode code: String) async throws -> UUID? {
        do {
            let response = try await client
                .rpc("lookup_referral_code", params: ["p_code": code])
                .execute()

            struct LookupRow: Decodable {
                let lookupReferralCode: UUID?
                enum CodingKeys: String, CodingKey {
                    case lookupReferralCode = "lookup_referral_code"
                }
            }

            let rows = try JSONDecoder.tv().decode([LookupRow].self, from: response.data)
            return rows.first?.lookupReferralCode
        } catch {
            throw error.asDomainError
        }
    }
}
