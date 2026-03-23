import Foundation
import Supabase

public final class RemoteRewardCardRepository: @unchecked Sendable {
    // MARK: - Dependencies

    private let client: SupabaseClient

    // MARK: - Init

    public init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - State

    public func fetchState(userId: UUID) async throws -> RewardCardState? {
        do {
            let rows: [RewardCardStateRow] = try await client
                .from("reward_card_states")
                .select("user_id, progress_value, cooldown_until, pending_quote_id, updated_at")
                .eq("user_id", value: userId.uuidString.lowercased())
                .limit(1)
                .execute()
                .value

            guard let row = rows.first else { return nil }
            return row.toDomain()
        } catch {
            throw error.asDomainError
        }
    }

    public func saveState(_ state: RewardCardState, userId: UUID) async throws {
        let payload = RewardCardStatePayload(
            user_id: userId.uuidString.lowercased(),
            progress_value: max(0, state.progressValue),
            cooldown_until: state.cooldownUntil?.toISO8601(),
            pending_quote_id: state.pendingQuoteID,
            updated_at: state.updatedAt.toISO8601()
        )

        do {
            _ = try await client
                .from("reward_card_states")
                .upsert(payload, onConflict: "user_id")
                .execute()
        } catch {
            throw error.asDomainError
        }
    }

    // MARK: - Unlocks

    public func fetchUnlockedQuotes(userId: UUID) async throws -> [UnlockedRewardQuote] {
        do {
            let rows: [RewardQuoteUnlockRow] = try await client
                .from("reward_quote_unlocks")
                .select("user_id, quote_id, quote_text, author, field, era, rarity, unlocked_at")
                .eq("user_id", value: userId.uuidString.lowercased())
                .order("unlocked_at", ascending: false)
                .execute()
                .value

            return rows.map { $0.toDomain() }
        } catch {
            throw error.asDomainError
        }
    }

    public func unlockQuote(_ quote: RewardQuote, unlockedAt: Date, userId: UUID) async throws {
        let payload = RewardQuoteUnlockPayload(
            user_id: userId.uuidString.lowercased(),
            quote_id: quote.id,
            quote_text: quote.text,
            author: quote.author,
            field: quote.field,
            era: quote.era,
            rarity: quote.rarity.rawValue,
            unlocked_at: unlockedAt.toISO8601()
        )

        do {
            _ = try await client
                .from("reward_quote_unlocks")
                .upsert(payload, onConflict: "user_id,quote_id")
                .execute()
        } catch {
            throw error.asDomainError
        }
    }
}

// MARK: - DTOs

private struct RewardCardStatePayload: Encodable {
    let user_id: String
    let progress_value: Int
    let cooldown_until: String?
    let pending_quote_id: String?
    let updated_at: String

    private enum CodingKeys: String, CodingKey {
        case user_id
        case progress_value
        case cooldown_until
        case pending_quote_id
        case updated_at
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(user_id, forKey: .user_id)
        try container.encode(progress_value, forKey: .progress_value)
        try container.encode(updated_at, forKey: .updated_at)

        if let cooldown_until {
            try container.encode(cooldown_until, forKey: .cooldown_until)
        } else {
            try container.encodeNil(forKey: .cooldown_until)
        }

        if let pending_quote_id {
            try container.encode(pending_quote_id, forKey: .pending_quote_id)
        } else {
            try container.encodeNil(forKey: .pending_quote_id)
        }
    }
}

private struct RewardQuoteUnlockPayload: Encodable {
    let user_id: String
    let quote_id: String
    let quote_text: String
    let author: String
    let field: String
    let era: String
    let rarity: String
    let unlocked_at: String
}

private struct RewardCardStateRow: Decodable {
    let user_id: UUID
    let progress_value: Int
    let cooldown_until: String?
    let pending_quote_id: String?
    let updated_at: String

    func toDomain() -> RewardCardState {
        RewardCardState(
            progressValue: progress_value,
            cooldownUntil: cooldown_until?.iso8601ToDateOrNow(),
            pendingQuoteID: pending_quote_id,
            updatedAt: updated_at.iso8601ToDateOrNow()
        )
    }
}

private struct RewardQuoteUnlockRow: Decodable {
    let user_id: UUID
    let quote_id: String
    let quote_text: String
    let author: String
    let field: String
    let era: String
    let rarity: String
    let unlocked_at: String

    func toDomain() -> UnlockedRewardQuote {
        let resolvedQuote = RewardQuoteLibrary.quote(id: quote_id) ?? RewardQuote(
            text: quote_text,
            author: author,
            field: field,
            era: era,
            rarity: RewardQuote.Rarity(rawValue: rarity) ?? .common
        )
        return UnlockedRewardQuote(
            quote: resolvedQuote,
            unlockedAt: unlocked_at.iso8601ToDateOrNow()
        )
    }
}
