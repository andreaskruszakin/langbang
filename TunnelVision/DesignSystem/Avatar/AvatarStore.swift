import Foundation
import Observation

/// Lightweight record describing a user's avatar metadata.
public struct AvatarRecord: Equatable {
    public let userId: String
    public var profileImageURL: String?
    public var username: String?
    public var displayName: String?
    public var updatedAt: Date

    public init(userId: String, profileImageURL: String? = nil, username: String? = nil, displayName: String? = nil, updatedAt: Date = Date()) {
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
    public static let shared = AvatarStore()

    public private(set) var records: [String: AvatarRecord] = [:]

    private init() {}

    public func record(for userId: String) -> AvatarRecord? {
        records[userId.lowercased()]
    }

    public func url(for userId: String) -> String? {
        record(for: userId)?.profileImageURL
    }

    public func upsert(_ record: AvatarRecord) {
        let key = record.userId.lowercased()
        let merged = record.merging(with: records[key])
        if records[key] != merged {
            records[key] = merged
            #if DEBUG
            print("[AvatarStore] upsert userId=\(key) url=\(merged.profileImageURL ?? "nil")")
            #endif
        }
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
            updatedAt: Date()
        )
        
        if records[key] != record {
            records[key] = record
            #if DEBUG
            print("[AvatarStore] upsert userId=\(key) url=\(record.profileImageURL ?? "nil")")
            #endif
        }
    }

    public func remove(userId: String) {
        records.removeValue(forKey: userId.lowercased())
    }

    public func reset() {
        records.removeAll()
    }
}

/// Helper object that publishes avatar URL updates for a given user ID.
@MainActor
@Observable
final class AvatarObserver {
    private(set) var url: String?

    private let userId: String
    private let fallbackURL: String?
    private let store: AvatarStore

    init(userId: String, fallbackURL: String? = nil, store: AvatarStore) {
        let normalized = userId.lowercased()
        self.userId = normalized
        self.fallbackURL = fallbackURL
        self.store = store
        updateURL()
        observeStore()
    }

    convenience init(userId: String, fallbackURL: String? = nil) {
        self.init(userId: userId, fallbackURL: fallbackURL, store: .shared)
    }

    private func updateURL() {
        url = store.url(for: userId) ?? fallbackURL
    }

    private func observeStore() {
        withObservationTracking { [weak self] in
            guard let self else { return }
            _ = store.records
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.updateURL()
                self.observeStore()
            }
        }
    }
}

