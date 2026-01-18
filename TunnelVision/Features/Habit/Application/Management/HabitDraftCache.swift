import Foundation

actor HabitDraftCache {
    private var storage: [UUID: (draft: HabitDraft, timestamp: Date)] = [:]

    func getValid(id: UUID, ttl: TimeInterval) -> HabitDraft? {
        guard let entry = storage[id],
              Date().timeIntervalSince(entry.timestamp) < ttl else {
            return nil
        }
        return entry.draft
    }

    func set(_ draft: HabitDraft, for id: UUID) {
        storage[id] = (draft: draft, timestamp: Date())
    }

    func invalidate(id: UUID) {
        storage.removeValue(forKey: id)
    }
}
