import Foundation
import CoreData
import Network

/// Central manager for queuing and retrying failed mutations (Outbox pattern).
/// Uses Core Data 'OutboxMutation' for persistence.
public final class OfflineMutationManager: @unchecked Sendable {
    
    private let store: OfflineStore
    private let monitor: NWPathMonitor
    private let monitorQueue = DispatchQueue(label: "com.tunnelvision.offline.monitor")
    private var isOnline: Bool = true
    
    public init(store: OfflineStore) {
        self.store = store
        self.monitor = NWPathMonitor()
        setupMonitor()
    }
    
    // MARK: - Public API
    
    /// Enqueues a mutation to be retried later.
    public func enqueue(
        type: String,
        entityId: UUID? = nil,
        payload: Encodable? = nil
    ) {
        // Encode before hopping to the context's queue, so only Sendable Data crosses into the closure.
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let payloadJSON = payload.flatMap { try? encoder.encode($0) }
        let context = store.newBackgroundContext()
        context.perform {
            let mutation = OutboxMutation(context: context)
            mutation.id = UUID()
            mutation.type = type
            mutation.entityId = entityId
            mutation.createdAt = Date.now
            mutation.retryCount = 0
            mutation.status = "pending"
            mutation.payloadJSON = payloadJSON

            self.store.save(context, source: #function)
            #if DEBUG
            print("📦 [OfflineMutation] Enqueued \(type) for \(entityId?.uuidString ?? "none")")
            #endif
        }
    }
    
    /// Returns all pending mutations.
    public func fetchPending() async -> [MutationRecord] {
        let context = store.newBackgroundContext()
        return await context.perform {
            let request = NSFetchRequest<OutboxMutation>(entityName: "OutboxMutation")
            request.predicate = NSPredicate(format: "status == %@", "pending")
            request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: true)]
            
            let rows = (try? context.fetch(request)) ?? []
            return rows.map { MutationRecord(from: $0) }
        }
    }
    
    /// Marks a mutation as completed and deletes it.
    public func markCompleted(id: UUID) {
        let context = store.newBackgroundContext()
        context.perform {
            let request = NSFetchRequest<OutboxMutation>(entityName: "OutboxMutation")
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            if let row = try? context.fetch(request).first {
                context.delete(row)
                self.store.save(context, source: #function)
            }
        }
    }
    
    /// Marks a mutation as failed, increments retry count.
    public func markFailed(id: UUID, error: String) {
        let context = store.newBackgroundContext()
        context.perform {
            let request = NSFetchRequest<OutboxMutation>(entityName: "OutboxMutation")
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            if let row = try? context.fetch(request).first {
                row.retryCount += 1
                row.lastError = error
                if row.retryCount >= 10 {
                    row.status = "failed"
                }
                self.store.save(context, source: #function)
            }
        }
    }
    
    // MARK: - Types
    
    public struct MutationRecord: Sendable {
        public let id: UUID
        public let type: String
        public let entityId: UUID?
        public let payloadJSON: Data?
        public let createdAt: Date
        
        init(from row: OutboxMutation) {
            self.id = row.id
            self.type = row.type
            self.entityId = row.entityId
            self.payloadJSON = row.payloadJSON
            self.createdAt = row.createdAt ?? Date.now
        }
    }
    
    // MARK: - Private
    
    private func setupMonitor() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            if online && self?.isOnline == false {
                #if DEBUG
                print("🌐 [OfflineMutation] Network restored, ready to flush mutations")
                #endif
                // We don't auto-flush here to avoid dependency cycles; 
                // Repositories or a high-level manager should trigger flush.
            }
            self?.isOnline = online
        }
        monitor.start(queue: monitorQueue)
    }
}
