import Foundation

/// Identifies a logical realtime subscription (schema/table/filter triple).
struct RealtimeChannelKey: Hashable {
    let schema: String
    let table: String?
    let filter: String?

    var description: String {
        var parts: [String] = [schema]
        if let table, !table.isEmpty { parts.append(table) }
        if let filter, !filter.isEmpty { parts.append(filter) }
        return parts.joined(separator: " · ")
    }
}

/// Describes a concrete realtime channel instance that was opened by the app.
struct RealtimeChannelDescriptor {
    let identifier: String
    let key: RealtimeChannelKey
    let source: String
    let openedAt: Date

    init(identifier: String, key: RealtimeChannelKey, source: String, openedAt: Date = Date()) {
        self.identifier = identifier
        self.key = key
        self.source = source
        self.openedAt = openedAt
    }

    var shortDescription: String {
        "[\(source)] \(key.description) (\(identifier))"
    }
}

/// Tracks realtime channel lifecycle events so developers can reason about egress usage.
actor RealtimeDiagnostics {
    static let shared = RealtimeDiagnostics()

    private var activeDescriptors: [String: RealtimeChannelDescriptor] = [:]
    private var activeCounts: [RealtimeChannelKey: Int] = [:]

    func recordSubscribe(_ descriptor: RealtimeChannelDescriptor) {
        activeDescriptors[descriptor.identifier] = descriptor
        activeCounts[descriptor.key, default: 0] += 1
        #if DEBUG
        let remaining = activeCounts[descriptor.key] ?? 0
        print("📡 Realtime subscribe → \(descriptor.shortDescription) active[\(descriptor.key.description)]=\(remaining)")
        #endif
    }

    func recordUnsubscribe(identifier: String, reason: String? = nil) {
        guard let descriptor = activeDescriptors.removeValue(forKey: identifier) else {
            #if DEBUG
            print("📡 Realtime unsubscribe (missing descriptor) id=\(identifier)")
            #endif
            return
        }

        if var count = activeCounts[descriptor.key] {
            count = max(count - 1, 0)
            if count == 0 {
                activeCounts.removeValue(forKey: descriptor.key)
            } else {
                activeCounts[descriptor.key] = count
            }
            #if DEBUG
            let suffix = reason.map { " reason=\($0)" } ?? ""
            print("📡 Realtime unsubscribe ← \(descriptor.shortDescription) remaining[\(descriptor.key.description)]=\(count)\(suffix)")
            #endif
        }
    }

    func activeSnapshot() -> [RealtimeChannelDescriptor] {
        Array(activeDescriptors.values)
    }
}

