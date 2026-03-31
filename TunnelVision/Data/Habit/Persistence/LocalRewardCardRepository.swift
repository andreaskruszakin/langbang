import Foundation

final class LocalRewardCardRepository: @unchecked Sendable {
    // MARK: - Keys

    private static let valueKeyPrefix = "habits.mainCardReward.value."
    private static let cooldownKeyPrefix = "habits.mainCardReward.cooldown."
    private static let unlockedQuoteIDsKeyPrefix = "habits.mainCardReward.unlockedQuotes."
    private static let pendingQuoteIDKeyPrefix = "habits.mainCardReward.pendingQuoteID."
    private static let updatedAtKeyPrefix = "habits.mainCardReward.updatedAt."
    private static let unlockSnapshotsKeyPrefix = "habits.mainCardReward.unlockSnapshots."

    // MARK: - Dependencies

    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let unlockedQuotesLock = NSLock()

    // MARK: - Init

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
    }

    // MARK: - State

    func fetchState(userId: UUID) -> RewardCardState? {
        let userKey = userId.uuidString.lowercased()
        let valueKey = Self.valueKeyPrefix + userKey
        let cooldownKey = Self.cooldownKeyPrefix + userKey
        let pendingQuoteKey = Self.pendingQuoteIDKeyPrefix + userKey
        let updatedAtKey = Self.updatedAtKeyPrefix + userKey

        let progressValue = max(0, defaults.integer(forKey: valueKey))
        let cooldownUntil = defaults.object(forKey: cooldownKey) as? Date
        let pendingQuoteID = defaults.string(forKey: pendingQuoteKey)
        let updatedAt = defaults.object(forKey: updatedAtKey) as? Date

        let hasStoredValue =
            defaults.object(forKey: valueKey) != nil ||
            cooldownUntil != nil ||
            pendingQuoteID != nil ||
            updatedAt != nil

        guard hasStoredValue else { return nil }
        return RewardCardState(
            progressValue: progressValue,
            cooldownUntil: cooldownUntil,
            pendingQuoteID: pendingQuoteID,
            updatedAt: updatedAt ?? .distantPast
        )
    }

    func saveState(_ state: RewardCardState, userId: UUID) {
        let userKey = userId.uuidString.lowercased()
        let valueKey = Self.valueKeyPrefix + userKey
        let cooldownKey = Self.cooldownKeyPrefix + userKey
        let pendingQuoteKey = Self.pendingQuoteIDKeyPrefix + userKey
        let updatedAtKey = Self.updatedAtKeyPrefix + userKey

        defaults.set(max(0, state.progressValue), forKey: valueKey)

        if let cooldownUntil = state.cooldownUntil {
            defaults.set(cooldownUntil, forKey: cooldownKey)
        } else {
            defaults.removeObject(forKey: cooldownKey)
        }

        if let pendingQuoteID = state.pendingQuoteID, !pendingQuoteID.isEmpty {
            defaults.set(pendingQuoteID, forKey: pendingQuoteKey)
        } else {
            defaults.removeObject(forKey: pendingQuoteKey)
        }

        defaults.set(state.updatedAt, forKey: updatedAtKey)
    }

    // MARK: - Unlocks

    func fetchUnlockedQuotes(userId: UUID) -> [UnlockedRewardQuote] {
        let userKey = userId.uuidString.lowercased()
        let snapshotKey = Self.unlockSnapshotsKeyPrefix + userKey

        if let data = defaults.data(forKey: snapshotKey),
           let snapshots = try? decoder.decode([UnlockedRewardQuoteSnapshot].self, from: data) {
            return snapshots.compactMap { snapshot in
                if let quote = RewardQuoteLibrary.quote(id: snapshot.id) {
                    return UnlockedRewardQuote(quote: quote, unlockedAt: snapshot.unlockedAt)
                }
                return snapshot.toDomain()
            }
        }

        let legacyKey = Self.unlockedQuoteIDsKeyPrefix + userKey
        let legacyIDs = defaults.stringArray(forKey: legacyKey) ?? []
        return legacyIDs.compactMap { quoteID in
            guard let quote = RewardQuoteLibrary.quote(id: quoteID) else { return nil }
            return UnlockedRewardQuote(quote: quote, unlockedAt: nil)
        }
    }

    func saveUnlockedQuotes(_ quotes: [UnlockedRewardQuote], userId: UUID) {
        unlockedQuotesLock.lock()
        defer { unlockedQuotesLock.unlock() }
        saveUnlockedQuotesLocked(quotes, userId: userId)
    }

    private func saveUnlockedQuotesLocked(_ quotes: [UnlockedRewardQuote], userId: UUID) {
        let userKey = userId.uuidString.lowercased()
        let snapshotKey = Self.unlockSnapshotsKeyPrefix + userKey
        let legacyKey = Self.unlockedQuoteIDsKeyPrefix + userKey

        let uniqueQuotes = Dictionary(grouping: quotes, by: \.id)
            .compactMap { $0.value.sorted { lhs, rhs in
                let leftDate = lhs.unlockedAt ?? .distantPast
                let rightDate = rhs.unlockedAt ?? .distantPast
                return leftDate > rightDate
            }.first }
            .sorted { lhs, rhs in
                let leftDate = lhs.unlockedAt ?? .distantPast
                let rightDate = rhs.unlockedAt ?? .distantPast
                if leftDate == rightDate {
                    return lhs.quote.author < rhs.quote.author
                }
                return leftDate > rightDate
            }

        let snapshots = uniqueQuotes.map(UnlockedRewardQuoteSnapshot.init)
        if let data = try? encoder.encode(snapshots) {
            defaults.set(data, forKey: snapshotKey)
        }
        defaults.set(uniqueQuotes.map(\.id).sorted(), forKey: legacyKey)
    }

    func cacheUnlockedQuote(_ quote: RewardQuote, unlockedAt: Date, userId: UUID) {
        unlockedQuotesLock.lock()
        defer { unlockedQuotesLock.unlock() }

        let existing = fetchUnlockedQuotes(userId: userId)
        guard existing.contains(where: { $0.id == quote.id }) == false else { return }

        saveUnlockedQuotesLocked(
            [UnlockedRewardQuote(quote: quote, unlockedAt: unlockedAt)] + existing,
            userId: userId
        )
    }
}

// MARK: - Local Snapshots

private struct UnlockedRewardQuoteSnapshot: Codable {
    let id: String
    let text: String
    let author: String
    let field: String
    let era: String
    let rarity: RewardQuote.Rarity
    let unlockedAt: Date?

    init(_ item: UnlockedRewardQuote) {
        self.id = item.quote.id
        self.text = item.quote.text
        self.author = item.quote.author
        self.field = item.quote.field
        self.era = item.quote.era
        self.rarity = item.quote.rarity
        self.unlockedAt = item.unlockedAt
    }

    func toDomain() -> UnlockedRewardQuote {
        UnlockedRewardQuote(
            quote: RewardQuote(
                text: text,
                author: author,
                field: field,
                era: era,
                rarity: rarity
            ),
            unlockedAt: unlockedAt
        )
    }
}
