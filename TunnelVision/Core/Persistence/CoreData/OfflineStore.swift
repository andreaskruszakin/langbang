import Foundation
import CoreData

public final class OfflineStore {
    public static let shared = OfflineStore()

    let container: NSPersistentContainer

    public init(inMemory: Bool = false) {
        let model = OfflineModel.makeModel()
        container = NSPersistentContainer(name: "OfflineStore", managedObjectModel: model)

        let description = NSPersistentStoreDescription()
        description.type = NSSQLiteStoreType
        description.shouldMigrateStoreAutomatically = true
        description.shouldInferMappingModelAutomatically = true
        if inMemory {
            description.url = URL(fileURLWithPath: "/dev/null")
        } else {
            description.url = Self.defaultStoreURL()
        }
        container.persistentStoreDescriptions = [description]

        container.loadPersistentStores { _, error in
            if let error {
                #if DEBUG
                print("❌ [OfflineStore] Failed to load store: \(error.localizedDescription)")
                #endif
            }
        }

        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        container.viewContext.automaticallyMergesChangesFromParent = true
    }

    var viewContext: NSManagedObjectContext { container.viewContext }

    public func newBackgroundContext() -> NSManagedObjectContext {
        let context = container.newBackgroundContext()
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        return context
    }

    private static func defaultStoreURL() -> URL {
        let fileManager = FileManager.default
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? fileManager.temporaryDirectory
        let directory = base.appendingPathComponent("TunnelVision", isDirectory: true)
        if !fileManager.fileExists(atPath: directory.path) {
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        return directory.appendingPathComponent("OfflineStore.sqlite")
    }
}
