import Foundation
import CoreData

final class LocalVisionRepository: @unchecked Sendable {
    private let store: OfflineStore

    init(store: OfflineStore) {
        self.store = store
    }

    func fetchVisionGroup(id: UUID) async -> VisionGroup? {
        let context = store.newBackgroundContext()
        return await context.perform {
            let request = NSFetchRequest<VisionLocal>(entityName: "VisionLocal")
            request.fetchLimit = 1
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            guard let row = try? context.fetch(request).first else { return nil }
            return self.mapVisionGroup(row)
        }
    }

    func fetchVisionGroups(userId: UUID) async -> [VisionGroup] {
        let context = store.newBackgroundContext()
        return await context.perform {
            let request = NSFetchRequest<VisionLocal>(entityName: "VisionLocal")
            request.predicate = NSPredicate(format: "userId == %@", userId as CVarArg)
            request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]
            let rows = (try? context.fetch(request)) ?? []
            return rows.map { self.mapVisionGroup($0) }
        }
    }

    func upsertVisionGroups(_ groups: [VisionGroup]) async {
        let context = store.newBackgroundContext()
        await context.perform {
            for group in groups {
                let request = NSFetchRequest<VisionLocal>(entityName: "VisionLocal")
                request.fetchLimit = 1
                request.predicate = NSPredicate(format: "id == %@", group.id as CVarArg)
                let row = (try? context.fetch(request).first) ?? VisionLocal(context: context)
                
                row.id = group.id
                row.userId = group.userId
                row.name = group.name
                row.emoji = group.emoji
                row.colorHex = group.colorHex
                row.createdAt = group.createdAt
            }
            self.store.save(context, source: #function)
        }
    }

    func deleteVisionGroup(id: UUID) async {
        let context = store.newBackgroundContext()
        await context.perform {
            let request = NSFetchRequest<VisionLocal>(entityName: "VisionLocal")
            request.fetchLimit = 1
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            if let row = try? context.fetch(request).first {
                context.delete(row)
            }
            self.store.save(context, source: #function)
        }
    }

    private func mapVisionGroup(_ row: VisionLocal) -> VisionGroup {
        VisionGroup(
            id: row.id,
            userId: row.userId,
            name: row.name,
            emoji: row.emoji,
            colorHex: row.colorHex,
            createdAt: row.createdAt ?? Date.now
        )
    }
}
