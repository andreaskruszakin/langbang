import Foundation

public actor HabitDraftCache {
    public init() {}
    
    private var storage: [UUID: (draft: HabitDraft, timestamp: Date)] = [:]

    public func getValid(id: UUID, ttl: TimeInterval) -> HabitDraft? {
        guard let entry = storage[id],
              Date().timeIntervalSince(entry.timestamp) < ttl else {
            return nil
        }
        return entry.draft
    }

    public func set(_ draft: HabitDraft, for id: UUID) {
        storage[id] = (draft: draft, timestamp: Date())
    }

    public func invalidate(id: UUID) {
        storage.removeValue(forKey: id)
    }
}
