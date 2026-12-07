import Foundation
import Observation

/// Lightweight record describing a user's avatar metadata.
public struct AvatarRecord: Equatable {
    public let userId: String
    public var profileImageURL: String?
    public var username: String?
    public var displayName: String?
    public var updatedAt: Date

    public init(userId: String, profileImageURL: String? = nil, username: String? = nil, displayName: String? = nil, updatedAt: Date = Date.now) {
        self.userId = userId
        self.profileImageURL = profileImageURL
        self.username = username
        self.displayName = displayName
        self.updatedAt = updatedAt
    }

    func merging(with other: AvatarRecord?) -> AvatarRecord {
        guard let other else { return self }
        // Prefer the newer record's values when both have values
        // This ensures updates (like new profile images) take precedence
        let useNewData = updatedAt >= other.updatedAt
        return AvatarRecord(
            userId: userId,
            profileImageURL: useNewData ? (profileImageURL ?? other.profileImageURL) : (other.profileImageURL ?? profileImageURL),
            username: useNewData ? (username ?? other.username) : (other.username ?? username),
            displayName: useNewData ? (displayName ?? other.displayName) : (other.displayName ?? displayName),
            updatedAt: max(updatedAt, other.updatedAt)
        )
    }
}

/// Central cache for avatar metadata resolved from Supabase.
@MainActor
@Observable
public final class AvatarStore: AvatarStoreProtocol {
    
    public static let shared: AvatarStoreProtocol = AvatarStore()

    public private(set) var records: [String: AvatarRecord] = [:]

    /// One observable URL per user. A view that watches `records` wakes on every write for any
    /// user, so loading a leaderboard woke every avatar on every tab. Watching an entry wakes
    /// only the avatars of the users that changed.
    @ObservationIgnored private var entries: [String: AvatarEntry] = [:]

    public init() {}

    func entry(for userId: String) -> AvatarEntry {
        let key = userId.lowercased()
        if let existing = entries[key] { return existing }
        let created = AvatarEntry(url: records[key]?.profileImageURL)
        entries[key] = created
        return created
    }

    private func syncEntries(_ keys: some Sequence<String>) {
        for key in keys {
            guard let entry = entries[key] else { continue }
            let url = records[key]?.profileImageURL
            if entry.url != url { entry.url = url }
        }
    }

    public func record(for userId: String) -> AvatarRecord? {
        records[userId.lowercased()]
    }

    public func url(for userId: String) -> String? {
        record(for: userId)?.profileImageURL
    }

    public func upsert(_ record: AvatarRecord) {
        upsert(records: [record])
    }

    public func upsert(records newRecords: [AvatarRecord]) {
        guard !newRecords.isEmpty else { return }

        var updatedRecords = records
        var changedKeys: [String] = []

        for record in newRecords {
            let key = record.userId.lowercased()
            let normalized = AvatarRecord(
                userId: key,
                profileImageURL: record.profileImageURL,
                username: record.username,
                displayName: record.displayName,
                updatedAt: record.updatedAt
            )
            let merged = normalized.merging(with: updatedRecords[key])
            if updatedRecords[key] != merged {
                updatedRecords[key] = merged
                changedKeys.append(key)
            }
        }

        guard !changedKeys.isEmpty else { return }

        records = updatedRecords
        syncEntries(changedKeys)
        #if DEBUG
        print("[AvatarStore] batch upsert changed=\(changedKeys.count)")
        #endif
    }

    /// Updates avatar data for a user. When `url` is provided (non-nil), it always replaces the existing URL.
    public func upsert(userId: String, url: String?, username: String? = nil, displayName: String? = nil) {
        let key = userId.lowercased()
        let existing = records[key]
        
        // When URL is explicitly provided, always use it (even if nil - to clear)
        // When URL is nil and we have existing data, keep the existing URL
        let finalURL: String?
        if url != nil {
            finalURL = url
        } else {
            finalURL = existing?.profileImageURL
        }
        
        let record = AvatarRecord(
            userId: key,
            profileImageURL: finalURL,
            username: username ?? existing?.username,
            displayName: displayName ?? existing?.displayName,
            updatedAt: Date.now
        )
        
        upsert(records: [record])
    }

    public func remove(userId: String) {
        let key = userId.lowercased()
        records.removeValue(forKey: key)
        syncEntries([key])
    }

    public func reset() {
        records.removeAll()
        syncEntries(Array(entries.keys))
    }
}

/// The avatar URL of one user, observed on its own. See `AvatarStore.entry(for:)`.
@MainActor
@Observable
final class AvatarEntry {
    fileprivate(set) var url: String?

    init(url: String?) {
        self.url = url
    }
}

/// Helper object that publishes avatar URL updates for a given user ID.
@MainActor
@Observable
final class AvatarObserver {
    private(set) var url: String?

    private let userId: String
    private let fallbackURL: String?
    private let entry: AvatarEntry

    init(userId: String, fallbackURL: String? = nil, store: AvatarStore) {
        let normalized = userId.lowercased()
        self.userId = normalized
        self.fallbackURL = fallbackURL
        self.entry = store.entry(for: normalized)
        updateURL()
        observeStore()
    }

    private func updateURL() {
        url = entry.url ?? fallbackURL
    }

    private func observeStore() {
        withObservationTracking { [weak self] in
            guard let self else { return }
            _ = entry.url
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.updateURL()
                self.observeStore()
            }
        }
    }
}
