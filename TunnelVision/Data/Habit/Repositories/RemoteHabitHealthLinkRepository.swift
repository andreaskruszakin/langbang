import Foundation
import Supabase

public final class RemoteHabitHealthLinkRepository: HabitHealthLinkRepositoryProtocol {
    private let client: SupabaseClient

    public init(client: SupabaseClient) {
        self.client = client
    }

    public func fetchHealthLink(habitId: UUID) async throws -> HabitHealthLink? {
        do {
            let rows: [HabitHealthLinkRow] = try await client
                .from("habit_health_links")
                .select()
                .eq("habit_id", value: habitId.uuidString.lowercased())
                .limit(1)
                .execute()
                .value
            guard let row = rows.first else { return nil }
            return map(row)
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchHealthLinks(habitIds: [UUID]) async throws -> [HabitHealthLink] {
        guard !habitIds.isEmpty else { return [] }
        do {
            let rows: [HabitHealthLinkRow] = try await client
                .from("habit_health_links")
                .select()
                .in("habit_id", values: habitIds.map { $0.uuidString.lowercased() })
                .execute()
                .value
            return rows.map(map)
        } catch {
            throw error.asDomainError
        }
    }

    public func upsertHealthLink(_ link: HabitHealthLink) async throws -> HabitHealthLink {
        let payload: [String: AnyCodable] = [
            "habit_id": AnyCodable(link.habitId.uuidString.lowercased()),
            "user_id": AnyCodable(link.userId.uuidString.lowercased()),
            "metric": AnyCodable(link.metric.rawValue),
            "source": AnyCodable(link.source),
            "is_active": AnyCodable(link.isActive)
        ]

        do {
            let row: HabitHealthLinkRow = try await client
                .from("habit_health_links")
                .upsert(payload, onConflict: "habit_id")
                .select()
                .single()
                .execute()
                .value
            return map(row)
        } catch {
            throw error.asDomainError
        }
    }

    public func deleteHealthLink(habitId: UUID) async throws {
        do {
            _ = try await client
                .from("habit_health_links")
                .delete()
                .eq("habit_id", value: habitId.uuidString.lowercased())
                .execute()
        } catch {
            throw error.asDomainError
        }
    }
}

private struct HabitHealthLinkRow: Decodable {
    let habit_id: UUID
    let user_id: UUID
    let metric: String
    let source: String
    let is_active: Bool
    let created_at: String
    let updated_at: String
}

private extension RemoteHabitHealthLinkRepository {
    func map(_ row: HabitHealthLinkRow) -> HabitHealthLink {
        HabitHealthLink(
            habitId: row.habit_id,
            userId: row.user_id,
            metric: HabitHealthMetric(rawValue: row.metric) ?? .stepCount,
            source: row.source,
            isActive: row.is_active,
            createdAt: row.created_at.iso8601ToDateOrNow(),
            updatedAt: row.updated_at.iso8601ToDateOrNow()
        )
    }
}

