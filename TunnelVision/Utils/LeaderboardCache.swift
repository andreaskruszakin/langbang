import Foundation

// Lightweight disk cache for Leaderboard entries to eliminate cold-load spinners
final class LeaderboardCache {
    static let shared = LeaderboardCache()

    private init() {}

    private func key(for metric: LeaderboardMetric) -> String {
        switch metric {
        case .streaks: return "leaderboard_cache_streaks"
        case .habitsDone: return "leaderboard_cache_habits"
        case .proofsTaken: return "leaderboard_cache_proofs"
        }
    }

    private struct Payload: Codable {
        let savedAt: Date
        let entries: [EntryDTO]
    }

    private struct EntryDTO: Codable {
        let id: UUID
        let username: String
        let avatarURL: String?
        let streaks: Int
        let habitsDone: Int
        let proofsTaken: Int
        let rank: Int

        init(from e: LeaderboardEntry) {
            id = e.id
            username = e.username
            avatarURL = e.avatarURL?.absoluteString
            streaks = e.streaks
            habitsDone = e.habitsDone
            proofsTaken = e.proofsTaken
            rank = e.rank
        }

        var model: LeaderboardEntry {
            var entry = LeaderboardEntry(
                id: id,
                username: username,
                avatarURL: avatarURL.flatMap(URL.init(string:)),
                streaks: streaks,
                habitsDone: habitsDone,
                proofsTaken: proofsTaken,
                rank: rank
            )
            return entry
        }
    }

    func save(_ entries: [LeaderboardEntry], metric: LeaderboardMetric) {
        let dto = entries.map(EntryDTO.init(from:))
        let payload = Payload(savedAt: Date(), entries: dto)
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(payload)
            UserDefaults.standard.set(data, forKey: key(for: metric))
        } catch {
            #if DEBUG
            print("⚠️ LeaderboardCache save failed: \(error)")
            #endif
        }
    }

    func load(metric: LeaderboardMetric) -> (savedAt: Date, entries: [LeaderboardEntry])? {
        guard let data = UserDefaults.standard.data(forKey: key(for: metric)) else { return nil }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let payload = try decoder.decode(Payload.self, from: data)
            return (payload.savedAt, payload.entries.map { $0.model })
        } catch {
            #if DEBUG
            print("⚠️ LeaderboardCache load failed: \(error)")
            #endif
            return nil
        }
    }
}


