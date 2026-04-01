import Foundation
import CoreData

final class LocalFriendRepository: @unchecked Sendable {
    private let store: OfflineStore

    init(store: OfflineStore) {
        self.store = store
    }

    func fetchFriends(ownerId: UUID) async -> [Friend] {
        let context = store.newBackgroundContext()
        return await context.perform {
            let request = NSFetchRequest<FriendLocal>(entityName: "FriendLocal")
            request.predicate = NSPredicate(format: "ownerId == %@", ownerId as CVarArg)
            let rows = (try? context.fetch(request)) ?? []
            return rows.map { self.mapFriend($0) }
        }
    }

    func upsertFriends(_ friends: [Friend], ownerId: UUID) async {
        let context = store.newBackgroundContext()
        await context.perform {
            for friend in friends {
                let request = NSFetchRequest<FriendLocal>(entityName: "FriendLocal")
                request.fetchLimit = 1
                request.predicate = NSPredicate(format: "id == %@", friend.id as CVarArg)
                let row = (try? context.fetch(request).first) ?? FriendLocal(context: context)
                
                row.id = friend.id
                row.requesterId = friend.requesterId
                row.addresseeId = friend.addresseeId
                row.status = friend.status.rawValue
                row.createdAt = friend.createdAt
                row.ownerId = ownerId
            }
            self.store.save(context, source: #function)
        }
    }

    func deleteFriend(id: UUID) async {
        let context = store.newBackgroundContext()
        await context.perform {
            let request = NSFetchRequest<FriendLocal>(entityName: "FriendLocal")
            request.fetchLimit = 1
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            if let row = try? context.fetch(request).first {
                context.delete(row)
            }
            self.store.save(context, source: #function)
        }
    }

    private func mapFriend(_ row: FriendLocal) -> Friend {
        Friend(
            id: row.id,
            requesterId: row.requesterId,
            addresseeId: row.addresseeId,
            status: FriendStatus(rawValue: row.status) ?? .pending,
            createdAt: row.createdAt ?? Date.now
        )
    }
}
