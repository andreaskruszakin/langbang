import Foundation

// MARK: - Habit Order Store

/// Persists user-defined habit display order using UserDefaults.
/// Order is stored as an array of habit UUIDs (top = first, bottom = last).
public protocol HabitOrderStoring: Sendable {
    var savedOrder: [UUID] { get }
    func saveOrder(_ ids: [UUID])
    func sortedByOrder<T>(_ items: [T], idKeyPath: KeyPath<T, UUID>) -> [T]
    func clearOrder()
}

public final class HabitOrderStore {
    public static let shared = HabitOrderStore()
    
    private let key = "habitDisplayOrder"
    private nonisolated(unsafe) let defaults: UserDefaults
    
    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }
    
    // MARK: - Public API
    
    /// Returns the saved order as an array of habit IDs (top to bottom).
    /// Returns empty array if no order has been saved.
    public var savedOrder: [UUID] {
        guard let strings = defaults.stringArray(forKey: key) else { return [] }
        return strings.compactMap { UUID(uuidString: $0) }
    }
    
    /// Saves a new habit order.
    public func saveOrder(_ ids: [UUID]) {
        let uniqueIds = dedupe(ids)
        let strings = uniqueIds.map { $0.uuidString }
        defaults.set(strings, forKey: key)
        #if DEBUG
        print("💾 [HabitOrderStore] Saved order for \(uniqueIds.count) habits")
        #endif
    }
    
    /// Sorts habits according to saved order.
    /// Habits not in the saved order appear at the end in their original order.
    public func sortedByOrder<T>(_ items: [T], idKeyPath: KeyPath<T, UUID>) -> [T] {
        let order = dedupe(savedOrder)
        guard !order.isEmpty else { return items }
        let orderMap = buildOrderMap(order)
        
        return items.enumerated().sorted { lhs, rhs in
            let lhsIndex = orderMap[lhs.element[keyPath: idKeyPath]] ?? Int.max
            let rhsIndex = orderMap[rhs.element[keyPath: idKeyPath]] ?? Int.max
            if lhsIndex != rhsIndex { return lhsIndex < rhsIndex }
            return lhs.offset < rhs.offset
        }
        .map { $0.element }
    }
    
    /// Clears the saved order.
    public func clearOrder() {
        defaults.removeObject(forKey: key)
    }

    private func dedupe(_ ids: [UUID]) -> [UUID] {
        var seen = Set<UUID>()
        var unique: [UUID] = []
        unique.reserveCapacity(ids.count)
        for id in ids where seen.insert(id).inserted {
            unique.append(id)
        }
        return unique
    }

    private func buildOrderMap(_ ids: [UUID]) -> [UUID: Int] {
        var map: [UUID: Int] = [:]
        map.reserveCapacity(ids.count)
        for (index, id) in ids.enumerated() {
            if map[id] == nil {
                map[id] = index
            }
        }
        return map
    }
}

extension HabitOrderStore: HabitOrderStoring {}
