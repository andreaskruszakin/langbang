import Foundation
import Realtime
import Supabase

private final class RealtimeRegistryEntry {
    let channel: RealtimeChannelV2
    let descriptor: RealtimeChannelDescriptor
    var refCount: Int
    var insertRouters: [EventKey: EventRouter<InsertAction>] = [:]
    var updateRouters: [EventKey: EventRouter<UpdateAction>] = [:]
    var deleteRouters: [EventKey: EventRouter<DeleteAction>] = [:]
    var subscribers: [UUID: SubscriberState] = [:]
    var stats = EntryStats()
    var registeredOperations: Set<OperationEventKey> = []

    init(channel: RealtimeChannelV2, descriptor: RealtimeChannelDescriptor, refCount: Int) {
        self.channel = channel
        self.descriptor = descriptor
        self.refCount = refCount
    }
}

private struct EntryStats {
    var joinCount: Int = 0
    var reuseCount: Int = 0
    var reconnectCount: Int = 0
    var peakSubscribers: Int = 0
    var systemEvents: [String] = []

    mutating func noteSubscribe(currentSubscribers: Int) {
        peakSubscribers = max(peakSubscribers, currentSubscribers)
    }
}

private struct SubscriberState {
    var insertTokens: [EventKey: UUID] = [:]
    var updateTokens: [EventKey: UUID] = [:]
    var deleteTokens: [EventKey: UUID] = [:]
    var operations: Set<OperationEventKey> = []
}

private struct EventKey: Hashable {
    let schema: String
    let table: String?
    let filter: String?
}

private enum EventOperation: String {
    case insert
    case update
    case delete
}

private struct OperationEventKey: Hashable {
    let operation: EventOperation
    let schema: String
    let table: String?
    let filter: String?
}

@inline(__always)
private func withLock<T>(_ lock: NSLock, _ body: () -> T) -> T {
    lock.lock()
    defer { lock.unlock() }
    return body()
}

actor RealtimeRegistry {
    private var entries: [RealtimeChannelKey: RealtimeRegistryEntry] = [:]
    private let client: RealtimeClientV2
    private let diagnostics: RealtimeDiagnostics

    init(client: RealtimeClientV2, diagnostics: RealtimeDiagnostics) {
        self.client = client
        self.diagnostics = diagnostics
    }

    func makeSubscription(
        key: RealtimeChannelKey,
        source: String,
        configure: (PooledRealtimeChannel) -> Void
    ) async throws -> RealtimeSubscription {
        let lease = try await acquireLease(key: key, source: source, configure: configure)
        return RealtimeSubscription(lease: lease)
    }

    private func acquireLease(
        key: RealtimeChannelKey,
        source: String,
        configure: (PooledRealtimeChannel) -> Void
    ) async throws -> RealtimeChannelLease {
        let subscriberId = UUID()
        if let entry = entries[key] {
            entry.refCount += 1
            entry.subscribers[subscriberId] = SubscriberState()
            entry.stats.reuseCount += 1
            entry.stats.noteSubscribe(currentSubscribers: entry.subscribers.count)
#if DEBUG
            reportStats(stage: "reuse", key: key, entry: entry)
#endif
            let handle = PooledRealtimeChannel(
                registerInsert: { schema, table, filter, callback in
                    self.registerInsert(entry: entry, subscriberId: subscriberId, key: key, schema: schema, table: table, filter: filter, callback: callback)
                },
                registerUpdate: { schema, table, filter, callback in
                    self.registerUpdate(entry: entry, subscriberId: subscriberId, key: key, schema: schema, table: table, filter: filter, callback: callback)
                },
                registerDelete: { schema, table, filter, callback in
                    self.registerDelete(entry: entry, subscriberId: subscriberId, key: key, schema: schema, table: table, filter: filter, callback: callback)
                }
            )
            configure(handle)
            return RealtimeChannelLease(channel: entry.channel, descriptor: entry.descriptor) { [weak self] reason in
                guard let self else { return }
                await self.release(key: key, descriptor: entry.descriptor, subscriberId: subscriberId, reason: reason)
            }
        }

        let identifier = makeIdentifier(for: key, source: source)
        let channel = client.channel(identifier)
        let descriptor = RealtimeChannelDescriptor(identifier: identifier, key: key, source: source)
        let entry = RealtimeRegistryEntry(channel: channel, descriptor: descriptor, refCount: 1)
        entry.stats.joinCount += 1
        entries[key] = entry
        entry.subscribers[subscriberId] = SubscriberState()
        entry.stats.noteSubscribe(currentSubscribers: entry.subscribers.count)
        let handle = PooledRealtimeChannel(
            registerInsert: { schema, table, filter, callback in
                self.registerInsert(entry: entry, subscriberId: subscriberId, key: key, schema: schema, table: table, filter: filter, callback: callback)
            },
            registerUpdate: { schema, table, filter, callback in
                self.registerUpdate(entry: entry, subscriberId: subscriberId, key: key, schema: schema, table: table, filter: filter, callback: callback)
            },
            registerDelete: { schema, table, filter, callback in
                self.registerDelete(entry: entry, subscriberId: subscriberId, key: key, schema: schema, table: table, filter: filter, callback: callback)
            }
        )
        configure(handle)
#if DEBUG
        _ = channel.onSystem { [weak self, weak entry] message in
            guard let self, let entry else { return }
            Task {
                await self.recordSystemEvent(stage: "system", key: key, entry: entry, event: message.event, payload: message.payload)
            }
        }
        reportStats(stage: "subscribe", key: key, entry: entry)
#endif
        try await channel.subscribeWithError()
        await diagnostics.recordSubscribe(descriptor)
        return RealtimeChannelLease(channel: channel, descriptor: descriptor) { [weak self] reason in
            guard let self else { return }
            await self.release(key: key, descriptor: descriptor, subscriberId: subscriberId, reason: reason)
        }
    }

    private func release(key: RealtimeChannelKey, descriptor: RealtimeChannelDescriptor, subscriberId: UUID, reason: String) async {
        guard let entry = entries[key] else { return }
        await removeSubscriber(entry: entry, subscriberId: subscriberId)
        entry.refCount -= 1
        if entry.refCount <= 0 {
            entries.removeValue(forKey: key)
            await cancelAllRouters(entry: entry)
            _ = await entry.channel.unsubscribe()
            await diagnostics.recordUnsubscribe(identifier: descriptor.identifier, reason: reason)
#if DEBUG
            reportStats(stage: "final-release", key: key, entry: entry, extra: "reason=\(reason)")
#endif
        }
    }

    private func makeIdentifier(for key: RealtimeChannelKey, source: String) -> String {
        let seed = "\(key.schema):\(key.table ?? "any"):\(key.filter ?? "all"):\(source)"
        let hash = abs(seed.hashValue)
        let suffix = UUID().uuidString.prefix(6)
        return "rt-\(hash)-\(suffix)"
    }

    private func registerInsert(
        entry: RealtimeRegistryEntry,
        subscriberId: UUID,
        key: RealtimeChannelKey,
        schema: String,
        table: String?,
        filter: String?,
        callback: @escaping @Sendable (InsertAction) -> Void
    ) {
        let eventKey = EventKey(schema: schema, table: table, filter: filter)
        let opKey = OperationEventKey(operation: .insert, schema: schema, table: table, filter: filter)

        var state = entry.subscribers[subscriberId] ?? SubscriberState()
        if state.operations.contains(opKey) {
#if DEBUG
            reportStats(stage: "register-insert-skip", key: key, entry: entry, extra: "duplicate for subscriber")
#endif
#if DEBUG
            assertInvariants(entry: entry, key: key)
#endif
            return
        }

        let router: EventRouter<InsertAction>
        if let existing = entry.insertRouters[eventKey] {
            router = existing
        } else {
            guard entry.channel.status != .subscribed else {
#if DEBUG
                print("⚠️ [RealtimeRegistry] Unable to register insert handler after subscribe for key=\(key)")
#endif
                return
            }
            router = EventRouter<InsertAction>()
            let upstream = entry.channel.onPostgresChange(
                InsertAction.self,
                schema: schema,
                table: table,
                filter: filter
            ) { action in
                router.broadcast(action)
            }
            router.setUpstream(upstream)
            entry.insertRouters[eventKey] = router
            entry.registeredOperations.insert(opKey)
        }
        let token = router.add(callback)
        state.insertTokens[eventKey] = token
        state.operations.insert(opKey)
        entry.subscribers[subscriberId] = state
#if DEBUG
        reportStats(stage: "register-insert", key: key, entry: entry)
#endif
#if DEBUG
        assertInvariants(entry: entry, key: key)
#endif
    }

    private func registerUpdate(
        entry: RealtimeRegistryEntry,
        subscriberId: UUID,
        key: RealtimeChannelKey,
        schema: String,
        table: String?,
        filter: String?,
        callback: @escaping @Sendable (UpdateAction) -> Void
    ) {
        let eventKey = EventKey(schema: schema, table: table, filter: filter)
        let opKey = OperationEventKey(operation: .update, schema: schema, table: table, filter: filter)

        var state = entry.subscribers[subscriberId] ?? SubscriberState()
        if state.operations.contains(opKey) {
#if DEBUG
            reportStats(stage: "register-update-skip", key: key, entry: entry, extra: "duplicate for subscriber")
#endif
#if DEBUG
            assertInvariants(entry: entry, key: key)
#endif
            return
        }

        let router: EventRouter<UpdateAction>
        if let existing = entry.updateRouters[eventKey] {
            router = existing
        } else {
            guard entry.channel.status != .subscribed else {
#if DEBUG
                print("⚠️ [RealtimeRegistry] Unable to register update handler after subscribe for key=\(key)")
#endif
                return
            }
            router = EventRouter<UpdateAction>()
            let upstream = entry.channel.onPostgresChange(
                UpdateAction.self,
                schema: schema,
                table: table,
                filter: filter
            ) { action in
                router.broadcast(action)
            }
            router.setUpstream(upstream)
            entry.updateRouters[eventKey] = router
            entry.registeredOperations.insert(opKey)
        }
        let token = router.add(callback)
        state.updateTokens[eventKey] = token
        state.operations.insert(opKey)
        entry.subscribers[subscriberId] = state
#if DEBUG
        reportStats(stage: "register-update", key: key, entry: entry)
#endif
#if DEBUG
        assertInvariants(entry: entry, key: key)
#endif
    }

    private func registerDelete(
        entry: RealtimeRegistryEntry,
        subscriberId: UUID,
        key: RealtimeChannelKey,
        schema: String,
        table: String?,
        filter: String?,
        callback: @escaping @Sendable (DeleteAction) -> Void
    ) {
        let eventKey = EventKey(schema: schema, table: table, filter: filter)
        let opKey = OperationEventKey(operation: .delete, schema: schema, table: table, filter: filter)

        var state = entry.subscribers[subscriberId] ?? SubscriberState()
        if state.operations.contains(opKey) {
#if DEBUG
            reportStats(stage: "register-delete-skip", key: key, entry: entry, extra: "duplicate for subscriber")
#endif
#if DEBUG
            assertInvariants(entry: entry, key: key)
#endif
            return
        }

        let router: EventRouter<DeleteAction>
        if let existing = entry.deleteRouters[eventKey] {
            router = existing
        } else {
            guard entry.channel.status != .subscribed else {
#if DEBUG
                print("⚠️ [RealtimeRegistry] Unable to register delete handler after subscribe for key=\(key)")
#endif
                return
            }
            router = EventRouter<DeleteAction>()
            let upstream = entry.channel.onPostgresChange(
                DeleteAction.self,
                schema: schema,
                table: table,
                filter: filter
            ) { action in
                router.broadcast(action)
            }
            router.setUpstream(upstream)
            entry.deleteRouters[eventKey] = router
            entry.registeredOperations.insert(opKey)
        }
        let token = router.add(callback)
        state.deleteTokens[eventKey] = token
        state.operations.insert(opKey)
        entry.subscribers[subscriberId] = state
#if DEBUG
        reportStats(stage: "register-delete", key: key, entry: entry)
#endif
#if DEBUG
        assertInvariants(entry: entry, key: key)
#endif
    }

    private func removeSubscriber(entry: RealtimeRegistryEntry, subscriberId: UUID) async {
        guard let state = entry.subscribers.removeValue(forKey: subscriberId) else { return }

        for (eventKey, token) in state.insertTokens {
            if let router = entry.insertRouters[eventKey] {
                let isEmpty = router.remove(token)
                if isEmpty {
                    entry.insertRouters.removeValue(forKey: eventKey)
                    let opKey = OperationEventKey(operation: .insert, schema: eventKey.schema, table: eventKey.table, filter: eventKey.filter)
                    entry.registeredOperations.remove(opKey)
                }
            }
        }

        for (eventKey, token) in state.updateTokens {
            if let router = entry.updateRouters[eventKey] {
                let isEmpty = router.remove(token)
                if isEmpty {
                    entry.updateRouters.removeValue(forKey: eventKey)
                    let opKey = OperationEventKey(operation: .update, schema: eventKey.schema, table: eventKey.table, filter: eventKey.filter)
                    entry.registeredOperations.remove(opKey)
                }
            }
        }

        for (eventKey, token) in state.deleteTokens {
            if let router = entry.deleteRouters[eventKey] {
                let isEmpty = router.remove(token)
                if isEmpty {
                    entry.deleteRouters.removeValue(forKey: eventKey)
                    let opKey = OperationEventKey(operation: .delete, schema: eventKey.schema, table: eventKey.table, filter: eventKey.filter)
                    entry.registeredOperations.remove(opKey)
                }
            }
        }
#if DEBUG
        if !state.operations.isEmpty {
            print("⚠️ [RealtimeRegistry] subscriber removed with remaining operations=\(state.operations.count)")
        }
#endif
#if DEBUG
        reportStats(stage: "remove-subscriber", key: entry.descriptor.key, entry: entry)
        assertInvariants(entry: entry, key: entry.descriptor.key)
#endif
    }

    private func cancelAllRouters(entry: RealtimeRegistryEntry) async {
        for (_, router) in entry.insertRouters {
            router.cancelAll()
        }
        entry.insertRouters.removeAll()

        for (_, router) in entry.updateRouters {
            router.cancelAll()
        }
        entry.updateRouters.removeAll()

        for (_, router) in entry.deleteRouters {
            router.cancelAll()
        }
        entry.deleteRouters.removeAll()
        entry.registeredOperations.removeAll()
    }

#if DEBUG
    private func reportStats(stage: String, key: RealtimeChannelKey, entry: RealtimeRegistryEntry, extra: String? = nil) {
        let handlerCount = entry.insertRouters.values.reduce(0) { $0 + $1.count() } +
            entry.updateRouters.values.reduce(0) { $0 + $1.count() } +
            entry.deleteRouters.values.reduce(0) { $0 + $1.count() }
        let routerCount = entry.insertRouters.count + entry.updateRouters.count + entry.deleteRouters.count
        let info = [
            "stage=\(stage)",
            "key=\(key.description)",
            "subs=\(entry.subscribers.count)",
            "peak=\(entry.stats.peakSubscribers)",
            "joins=\(entry.stats.joinCount)",
            "reuse=\(entry.stats.reuseCount)",
            "reconnects=\(entry.stats.reconnectCount)",
            "routers=\(routerCount)",
            "handlers=\(handlerCount)"
        ].joined(separator: " ")
        if let extra {
            print("📡 [RealtimeRegistry] \(info) \(extra)")
        } else {
            print("📡 [RealtimeRegistry] \(info)")
        }
    }

    private func recordSystemEvent(stage: String, key: RealtimeChannelKey, entry: RealtimeRegistryEntry, event: String, payload: JSONObject) async {
        entry.stats.systemEvents.append(event)
        if event.contains("reconnect") || event.contains("close") || event.contains("error") {
            entry.stats.reconnectCount += 1
        }
        let context = [
            "event=\(event)",
            "reason=\(payload["reason"] ?? "nil")"
        ].joined(separator: " ")
        print("📡 [RealtimeRegistry] system stage=\(stage) key=\(key.description) \(context)")
    }

    private func assertInvariants(entry: RealtimeRegistryEntry, key: RealtimeChannelKey) {
        let routerCount = entry.insertRouters.count + entry.updateRouters.count + entry.deleteRouters.count
        let handlerCount = entry.insertRouters.values.reduce(0) { $0 + $1.count() } +
            entry.updateRouters.values.reduce(0) { $0 + $1.count() } +
            entry.deleteRouters.values.reduce(0) { $0 + $1.count() }
        let expectedRouters = entry.registeredOperations.count
        assert(routerCount == expectedRouters, "Duplicate handler registration for \(key.description): routers=\(routerCount) expected=\(expectedRouters)")
        assert(handlerCount >= routerCount, "Unexpected handler state for \(key.description): handlers=\(handlerCount) routers=\(routerCount)")
    }
#endif
}

final class RealtimeChannelLease {
    let channel: RealtimeChannelV2
    private let releaseClosure: @Sendable (String) async -> Void
    private let state = ReleaseState()

    init(channel: RealtimeChannelV2, descriptor: RealtimeChannelDescriptor, release: @escaping @Sendable (String) async -> Void) {
        self.channel = channel
        self.releaseClosure = release
    }

    func release(reason: String = "release") async {
        let shouldRelease = await state.beginIfNeeded()

        if shouldRelease {
            await releaseClosure(reason)
        }
    }

    deinit {
        let state = self.state
        let releaseClosure = self.releaseClosure
        let reason = "deinit"
        Task {
            let shouldRelease = await state.beginIfNeeded()
            if shouldRelease {
                await releaseClosure(reason)
            }
        }
    }
}

private actor ReleaseState {
    private var hasReleased = false

    func beginIfNeeded() -> Bool {
        if hasReleased { return false }
        hasReleased = true
        return true
    }
}

final class RealtimeSubscription {
    private let lock = NSLock()
    private var lease: RealtimeChannelLease?
    let channel: RealtimeChannelV2

    init(lease: RealtimeChannelLease) {
        self.lease = lease
        self.channel = lease.channel
    }

    func cancel(reason: String = "cancel") async {
        let lease: RealtimeChannelLease? = withLock(lock) {
            let current = self.lease
        self.lease = nil
            return current
        }
        guard let lease else { return }
        await lease.release(reason: reason)
    }

    deinit {
        let lease = self.lease
        Task {
            if let lease {
                await lease.release(reason: "deinit")
            }
        }
    }
}

struct PooledRealtimeChannel {
    private let registerInsert: (String, String?, String?, @escaping @Sendable (InsertAction) -> Void) -> Void
    private let registerUpdate: (String, String?, String?, @escaping @Sendable (UpdateAction) -> Void) -> Void
    private let registerDelete: (String, String?, String?, @escaping @Sendable (DeleteAction) -> Void) -> Void

    init(
        registerInsert: @escaping (String, String?, String?, @escaping @Sendable (InsertAction) -> Void) -> Void,
        registerUpdate: @escaping (String, String?, String?, @escaping @Sendable (UpdateAction) -> Void) -> Void,
        registerDelete: @escaping (String, String?, String?, @escaping @Sendable (DeleteAction) -> Void) -> Void
    ) {
        self.registerInsert = registerInsert
        self.registerUpdate = registerUpdate
        self.registerDelete = registerDelete
    }

    func onPostgresChange(
        _: InsertAction.Type,
        schema: String = "public",
        table: String? = nil,
        filter: String? = nil,
        callback: @escaping @Sendable (InsertAction) -> Void
    ) {
        registerInsert(schema, table, filter, callback)
    }

    func onPostgresChange(
        _: UpdateAction.Type,
        schema: String = "public",
        table: String? = nil,
        filter: String? = nil,
        callback: @escaping @Sendable (UpdateAction) -> Void
    ) {
        registerUpdate(schema, table, filter, callback)
    }

    func onPostgresChange(
        _: DeleteAction.Type,
        schema: String = "public",
        table: String? = nil,
        filter: String? = nil,
        callback: @escaping @Sendable (DeleteAction) -> Void
    ) {
        registerDelete(schema, table, filter, callback)
    }
}

final class EventRouter<Action> {
    private let lock = NSLock()
    private var callbacks: [UUID: @Sendable (Action) -> Void] = [:]
    private var upstream: Supabase.RealtimeSubscription?

    func setUpstream(_ subscription: Supabase.RealtimeSubscription) {
        withLock(lock) { upstream = subscription }
    }

    func add(_ callback: @escaping @Sendable (Action) -> Void) -> UUID {
        withLock(lock) {
        let id = UUID()
        callbacks[id] = callback
        return id
        }
    }

    func remove(_ id: UUID) -> Bool {
        let cancelledSubscription: Supabase.RealtimeSubscription? = withLock(lock) {
        callbacks.removeValue(forKey: id)
        let shouldCancel = callbacks.isEmpty
            guard shouldCancel else { return nil }
            let upstream = self.upstream
            self.upstream = nil
            return upstream
        }
        cancelledSubscription?.cancel()
        return cancelledSubscription != nil
    }

    func cancelAll() {
        let cancelledSubscription: Supabase.RealtimeSubscription? = withLock(lock) {
        let upstream = self.upstream
        callbacks.removeAll()
        self.upstream = nil
            return upstream
        }
        cancelledSubscription?.cancel()
    }

    func broadcast(_ action: Action) {
        let handlers = withLock(lock) { Array(callbacks.values) }
        for callback in handlers {
            callback(action)
        }
    }

    func count() -> Int {
        withLock(lock) { callbacks.count }
    }
}

