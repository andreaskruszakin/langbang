import Foundation
import Combine

/// Lightweight record describing a user's avatar metadata.
struct AvatarRecord: Equatable {
    let userId: String
    var profileImageURL: String?
    var username: String?
    var displayName: String?
    var updatedAt: Date

    func merging(with other: AvatarRecord?) -> AvatarRecord {
        guard let other else { return self }
        return AvatarRecord(
            userId: userId,
            profileImageURL: profileImageURL ?? other.profileImageURL,
            username: username ?? other.username,
            displayName: displayName ?? other.displayName,
            updatedAt: updatedAt > other.updatedAt ? updatedAt : other.updatedAt
        )
    }
}

/// Central cache for avatar metadata resolved from Supabase.
@MainActor
final class AvatarStore: ObservableObject {
    static let shared = AvatarStore()

    @Published private(set) var records: [String: AvatarRecord] = [:]

    private init() {}

    func record(for userId: String) -> AvatarRecord? {
        records[userId]
    }

    func url(for userId: String) -> String? {
        record(for: userId)?.profileImageURL
    }

    func upsert(_ record: AvatarRecord) {
        let merged = record.merging(with: records[record.userId])
        if records[record.userId] != merged {
            records[record.userId] = merged
        }
    }

    func upsert(userId: String, url: String?, username: String? = nil, displayName: String? = nil) {
        let record = AvatarRecord(
            userId: userId,
            profileImageURL: url,
            username: username,
            displayName: displayName,
            updatedAt: Date()
        )
        upsert(record)
    }

    func remove(userId: String) {
        records.removeValue(forKey: userId)
    }

    func reset() {
        records.removeAll()
    }
}

/// Helper object that publishes avatar URL updates for a given user ID.
@MainActor
final class AvatarObserver: ObservableObject {
    @Published private(set) var url: String?

    private let userId: String
    private var cancellable: AnyCancellable?

    init(userId: String, fallbackURL: String? = nil, store: AvatarStore = .shared) {
        self.userId = userId
        self.url = store.url(for: userId) ?? fallbackURL
        cancellable = store.$records
            .map { $0[userId]?.profileImageURL }
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] newURL in
                self?.url = newURL ?? fallbackURL
            }
    }

    deinit {
        cancellable?.cancel()
    }
}


