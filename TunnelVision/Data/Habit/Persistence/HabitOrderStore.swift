import Foundation

/// Persists user-defined habit display order using UserDefaults.
public final class HabitOrderStore: HabitOrderStoring {
    public static let shared = HabitOrderStore()
    
    private let key = "habitDisplayOrder"
    private nonisolated(unsafe) let defaults: UserDefaults
    
    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }
    
    // MARK: - Public API
    
    public var savedOrder: [UUID] {
        guard let strings = defaults.stringArray(forKey: key) else { return [] }
        return strings.compactMap { UUID(uuidString: $0) }
    }
    
    public func saveOrder(_ ids: [UUID]) {
        let strings = ids.map { $0.uuidString }
        defaults.set(strings, forKey: key)
        #if DEBUG
        print("💾 [HabitOrderStore] Saved order for \(ids.count) habits")
        #endif
    }
    
    public func sortedByOrder<T>(_ items: [T], idKeyPath: KeyPath<T, UUID>) -> [T] {
        let order = savedOrder
        guard !order.isEmpty else { return items }
        
        let orderMap = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        
        return items.enumerated().sorted { lhs, rhs in
            let lhsIndex = orderMap[lhs.element[keyPath: idKeyPath]] ?? Int.max
            let rhsIndex = orderMap[rhs.element[keyPath: idKeyPath]] ?? Int.max
            if lhsIndex != rhsIndex { return lhsIndex < rhsIndex }
            return lhs.offset < rhs.offset
        }
        .map { $0.element }
    }
    
    public func clearOrder() {
        defaults.removeObject(forKey: key)
    }
}
