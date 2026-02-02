import Foundation

/// Persists user-defined habit display order.
/// Order is stored as an array of habit UUIDs (top = first, bottom = last).
public protocol HabitOrderStoringProtocol: Sendable {
    var savedOrder: [UUID] { get }
    func saveOrder(_ ids: [UUID])
    func sortedByOrder<T>(_ items: [T], idKeyPath: KeyPath<T, UUID>) -> [T]
    func clearOrder()
}
