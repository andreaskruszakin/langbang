import Foundation
import Supabase

// MARK: - Protocol

protocol HabitEtagServiceType {
    func fetchServerEtag(habitId: UUID, dayKey: String) async throws -> Date?
    func assertNotConflicted(habitId: UUID, dayKey: String, clientEtag: Date?) async throws
}

// MARK: - Implementation

final class HabitEtagService: HabitEtagServiceType {
    private let client: SupabaseClient

    init(client: SupabaseClient = SupabaseManager.shared.client) {
        self.client = client
    }

    func fetchServerEtag(habitId: UUID, dayKey: String) async throws -> Date? {
        struct ProgressNested: Decodable { let updated_at: Date? }
        struct EtagRow: Decodable {
            let updated_at: Date?
            let habit_progress: [ProgressNested]?
        }
        let res = try await client
            .from("habit_occurrences")
            .select("""
                updated_at,
                habit_progress:habit_progress (
                    updated_at
                )
            """)
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("day_key", value: DayKeyUtils.sanitize(dayKey))
            .limit(1)
            .execute()
        let dec = JSONDecoder.tv()
        dec.dateDecodingStrategy = .tv_iso8601Compatible
        let rows = try dec.decode([EtagRow].self, from: res.data)
        guard let row = rows.first else { return nil }
        let progressEtag = row.habit_progress?.compactMap { $0.updated_at }.max()
        let candidates = [row.updated_at, progressEtag].compactMap { $0 }
        return candidates.max()
    }

    func assertNotConflicted(habitId: UUID, dayKey: String, clientEtag: Date?) async throws {
        guard let clientEtag else { return }
        if let serverEtag = try await fetchServerEtag(habitId: habitId, dayKey: dayKey),
           serverEtag > clientEtag {
            throw ServiceError.conflict
        }
    }
}
