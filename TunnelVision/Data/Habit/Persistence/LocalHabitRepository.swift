import Foundation
import CoreData

/// Local Core Data cache for habits/occurrences/progress.
/// Uses background contexts for reads/writes per Apple Core Data guidance.
final class LocalHabitRepository: @unchecked Sendable {
    private let store: OfflineStore
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(store: OfflineStore) {
        self.store = store
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    // MARK: - Habits

    func fetchHabit(id: UUID) async -> Habit? {
        let context = store.newBackgroundContext()
        return await context.perform { [self, decoder] in
            let request = NSFetchRequest<HabitLocal>(entityName: "HabitLocal")
            request.fetchLimit = 1
            request.predicate = NSPredicate(format: "id == %@ AND isSoftDeleted == NO", id as CVarArg)
            guard let row = try? context.fetch(request).first else { return nil }
            return decodeHabit(from: row, decoder: decoder)
        }
    }

    func fetchHabits(userId: UUID) async -> [Habit] {
        let context = store.newBackgroundContext()
        return await context.perform { [self, decoder] in
            let request = NSFetchRequest<HabitLocal>(entityName: "HabitLocal")
            request.predicate = NSPredicate(format: "userId == %@ AND isSoftDeleted == NO", userId as CVarArg)
            request.sortDescriptors = [
                NSSortDescriptor(key: "updatedAt", ascending: false)
            ]
            let rows = (try? context.fetch(request)) ?? []
            return rows.compactMap { decodeHabit(from: $0, decoder: decoder) }
        }
    }

    func fetchHabits(ids: [UUID]) async -> [Habit] {
        guard ids.isEmpty == false else { return [] }
        let context = store.newBackgroundContext()
        return await context.perform { [self, decoder] in
            let request = NSFetchRequest<HabitLocal>(entityName: "HabitLocal")
            request.predicate = NSPredicate(format: "id IN %@ AND isSoftDeleted == NO", ids)
            let rows = (try? context.fetch(request)) ?? []
            return rows.compactMap { decodeHabit(from: $0, decoder: decoder) }
        }
    }

    func fetchHabitCount(userId: UUID) async -> Int {
        let context = store.newBackgroundContext()
        return await context.perform {
            let request = NSFetchRequest<HabitLocal>(entityName: "HabitLocal")
            request.predicate = NSPredicate(format: "userId == %@ AND isSoftDeleted == NO", userId as CVarArg)
            return (try? context.count(for: request)) ?? 0
        }
    }

    func upsertHabit(_ habit: Habit) async {
        await upsertHabits([habit])
    }

    func upsertHabits(_ habits: [Habit]) async {
        guard habits.isEmpty == false else { return }
        let context = store.newBackgroundContext()
        await context.perform { [self, encoder] in
            let ids = habits.map { $0.id }
            let request = NSFetchRequest<HabitLocal>(entityName: "HabitLocal")
            request.predicate = NSPredicate(format: "id IN %@", ids as CVarArg)
            let existingRows = (try? context.fetch(request)) ?? []
            
            // Deduplicate existing rows by ID, keeping the first occurrence
            // This handles CoreData corruption or duplicate inserts
            let existingMap = Dictionary(existingRows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            
            for habit in habits {
                let row = existingMap[habit.id] ?? HabitLocal(context: context)
                row.id = habit.id
                row.userId = habit.userId
                row.title = habit.title
                row.emoji = habit.emoji
                row.habitType = habit.habitType.rawValue
                row.recurrenceFrequency = habit.recurrence.frequency.rawValue
                row.recurrenceDaysJSON = encodeDays(habit.recurrence.days)
                row.createdAt = habit.createdAt
                row.updatedAt = habit.updatedAt
                row.deletedAt = nil
                row.isSoftDeleted = false
                row.payloadJSON = try? encoder.encode(habit)
            }
            self.store.save(context, source: #function)
        }
    }

    func softDeleteHabit(id: UUID) async {
        let context = store.newBackgroundContext()
        await context.perform {
            let request = NSFetchRequest<HabitLocal>(entityName: "HabitLocal")
            request.fetchLimit = 1
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            if let row = try? context.fetch(request).first {
                row.isSoftDeleted = true
                row.deletedAt = Date.now
            }

            let occurrenceRequest = NSFetchRequest<OccurrenceLocal>(entityName: "OccurrenceLocal")
            occurrenceRequest.predicate = NSPredicate(format: "habitId == %@", id as CVarArg)
            let occurrences = (try? context.fetch(occurrenceRequest)) ?? []
            for occurrence in occurrences {
                occurrence.isSoftDeleted = true
            }
            self.store.save(context, source: #function)
        }
    }

    // MARK: - Occurrences

    func fetchHabitOccurrence(id: UUID) async -> HabitOccurrence? {
        let context = store.newBackgroundContext()
        return await context.perform {
            let request = NSFetchRequest<OccurrenceLocal>(entityName: "OccurrenceLocal")
            request.fetchLimit = 1
            request.predicate = NSPredicate(format: "id == %@ AND isSoftDeleted == NO", id as CVarArg)
            guard let row = try? context.fetch(request).first else { return nil }
            return self.mapOccurrences([row], in: context).first
        }
    }

    func fetchHabitOccurrences(habitId: UUID, dayKey: String) async -> [HabitOccurrence] {
        let context = store.newBackgroundContext()
        return await context.perform {
            let request = NSFetchRequest<OccurrenceLocal>(entityName: "OccurrenceLocal")
            request.predicate = NSPredicate(format: "habitId == %@ AND dayKey == %@ AND isSoftDeleted == NO", habitId as CVarArg, dayKey)
            let rows = (try? context.fetch(request)) ?? []
            return self.mapOccurrences(rows, in: context)
        }
    }

    func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async -> UUID? {
        let context = store.newBackgroundContext()
        return await context.perform {
            let request = NSFetchRequest<OccurrenceLocal>(entityName: "OccurrenceLocal")
            request.fetchLimit = 1
            request.predicate = NSPredicate(format: "habitId == %@ AND dayKey == %@ AND isSoftDeleted == NO", habitId as CVarArg, dayKey)
            return (try? context.fetch(request).first)?.id
        }
    }

    func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async -> [HabitOccurrence] {
        let context = store.newBackgroundContext()
        return await context.perform { [self] in
            let request = NSFetchRequest<OccurrenceLocal>(entityName: "OccurrenceLocal")
            request.predicate = NSPredicate(
                format: "habitId == %@ AND dayKey >= %@ AND dayKey <= %@ AND isSoftDeleted == NO",
                habitId as CVarArg, fromDayKey, toDayKey
            )
            let rows = (try? context.fetch(request)) ?? []
            return mapOccurrences(rows, in: context)
        }
    }

    func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async -> [HabitOccurrence] {
        // OccurrenceLocal doesn't store userId; join via HabitLocal.
        let context = store.newBackgroundContext()
        return await context.perform { [self] in
            // Reads only the id column. Fetching object IDs and faulting each habit in was one
            // query per habit.
            let habitRequest = NSFetchRequest<NSDictionary>(entityName: "HabitLocal")
            habitRequest.resultType = .dictionaryResultType
            habitRequest.propertiesToFetch = ["id"]
            habitRequest.predicate = NSPredicate(format: "userId == %@ AND isSoftDeleted == NO", userId as CVarArg)
            let habitUUIDs = ((try? context.fetch(habitRequest)) ?? []).compactMap { $0["id"] as? UUID }
            guard habitUUIDs.isEmpty == false else { return [] }

            let request = NSFetchRequest<OccurrenceLocal>(entityName: "OccurrenceLocal")
            request.predicate = NSPredicate(
                format: "habitId IN %@ AND dayKey >= %@ AND dayKey <= %@ AND isSoftDeleted == NO",
                habitUUIDs, fromDayKey, toDayKey
            )
            let rows = (try? context.fetch(request)) ?? []
            return mapOccurrences(rows, in: context)
        }
    }

    func upsertOccurrences(_ occurrences: [HabitOccurrence]) async {
        guard occurrences.isEmpty == false else { return }
        let context = store.newBackgroundContext()
        await context.perform {
            let ids = occurrences.map { $0.id }
            let request = NSFetchRequest<OccurrenceLocal>(entityName: "OccurrenceLocal")
            request.predicate = NSPredicate(format: "id IN %@", ids as CVarArg)
            let existingRows = (try? context.fetch(request)) ?? []
            
            // Deduplicate existing rows by ID, keeping the first occurrence
            // This handles CoreData corruption or duplicate inserts
            let existingMap = Dictionary(existingRows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            
            for occurrence in occurrences {
                let row = existingMap[occurrence.id] ?? OccurrenceLocal(context: context)
                row.id = occurrence.id
                row.habitId = occurrence.habitId
                row.dayKey = occurrence.dayKey
                row.startAt = occurrence.startAt
                row.endAt = occurrence.endAt
                row.updatedAt = occurrence.updatedAt
                row.isSoftDeleted = false

                if let progress = occurrence.progress {
                    self.upsertProgress(progress, occurrenceId: occurrence.id, in: context)
                }
            }
            self.store.save(context, source: #function)
        }
    }

    func softDeleteOccurrence(id: UUID) async {
        let context = store.newBackgroundContext()
        await context.perform {
            let request = NSFetchRequest<OccurrenceLocal>(entityName: "OccurrenceLocal")
            request.fetchLimit = 1
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            if let row = try? context.fetch(request).first {
                row.isSoftDeleted = true
            }
            self.store.save(context, source: #function)
        }
    }

    // MARK: - Progress

    func fetchHabitProgress(id: UUID) async -> HabitOccurrence.ProgressData? {
        let context = store.newBackgroundContext()
        return await context.perform { [self] in
            let request = NSFetchRequest<ProgressLocal>(entityName: "ProgressLocal")
            request.fetchLimit = 1
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            guard let row = try? context.fetch(request).first else { return nil }
            return mapProgress(row)
        }
    }

    func fetchHabitProgress(occurrenceId: UUID) async -> [HabitOccurrence.ProgressData] {
        let context = store.newBackgroundContext()
        return await context.perform { [self] in
            let request = NSFetchRequest<ProgressLocal>(entityName: "ProgressLocal")
            request.predicate = NSPredicate(format: "occurrenceId == %@", occurrenceId as CVarArg)
            let rows = (try? context.fetch(request)) ?? []
            return rows.map { mapProgress($0) }
        }
    }

    func upsertProgress(_ progress: HabitOccurrence.ProgressData, occurrenceId: UUID) async {
        let context = store.newBackgroundContext()
        await context.perform {
            self.upsertProgress(progress, occurrenceId: occurrenceId, in: context)
            self.store.save(context, source: #function)
        }
    }

    func deleteProgress(id: UUID) async {
        let context = store.newBackgroundContext()
        await context.perform {
            let request = NSFetchRequest<ProgressLocal>(entityName: "ProgressLocal")
            request.fetchLimit = 1
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            if let row = try? context.fetch(request).first {
                context.delete(row)
            }
            self.store.save(context, source: #function)
        }
    }

    func deleteProgress(occurrenceId: UUID) async {
        let context = store.newBackgroundContext()
        await context.perform {
            let request = NSFetchRequest<ProgressLocal>(entityName: "ProgressLocal")
            request.predicate = NSPredicate(format: "occurrenceId == %@", occurrenceId as CVarArg)
            let rows = (try? context.fetch(request)) ?? []
            for row in rows {
                context.delete(row)
            }
            self.store.save(context, source: #function)
        }
    }

    // MARK: - Helpers

    private func decodeHabit(from row: HabitLocal, decoder: JSONDecoder) -> Habit? {
        if let data = row.payloadJSON, let habit = try? decoder.decode(Habit.self, from: data) {
            return habit
        }
        return nil
    }

    private func encodeDays(_ days: Set<Int>) -> String? {
        guard days.isEmpty == false else { return nil }
        return (try? encoder.encode(Array(days))).flatMap { String(data: $0, encoding: .utf8) }
    }

    /// Maps many occurrences with their progress in one query per 500 rows. Mapping them one at
    /// a time ran a progress query per occurrence, hundreds for a streak or insights range.
    private func mapOccurrences(_ rows: [OccurrenceLocal], in context: NSManagedObjectContext) -> [HabitOccurrence] {
        guard rows.isEmpty == false else { return [] }
        var progressByOccurrence: [UUID: HabitOccurrence.ProgressData] = [:]
        let ids = rows.map(\.id)
        for start in stride(from: 0, to: ids.count, by: 500) {
            let chunk = Array(ids[start..<min(start + 500, ids.count)])
            let request = NSFetchRequest<ProgressLocal>(entityName: "ProgressLocal")
            request.predicate = NSPredicate(format: "occurrenceId IN %@", chunk)
            for row in (try? context.fetch(request)) ?? [] where progressByOccurrence[row.occurrenceId] == nil {
                progressByOccurrence[row.occurrenceId] = mapProgress(row)
            }
        }
        return rows.map { row in
            HabitOccurrence(
                id: row.id,
                habitId: row.habitId,
                dayKey: row.dayKey,
                startAt: row.startAt,
                endAt: row.endAt,
                updatedAt: row.updatedAt ?? Date.now,
                progress: progressByOccurrence[row.id]
            )
        }
    }

    private func mapProgress(_ row: ProgressLocal) -> HabitOccurrence.ProgressData {
        let unit = ProgressUnit(rawValue: row.unit ?? "") ?? .reps
        return HabitOccurrence.ProgressData(
            id: row.id,
            value: row.value,
            unit: unit,
            completed: row.completed,
            completedAt: row.completedAt,
            isSkipped: row.isSkipped,
            updatedAt: row.updatedAt ?? Date.now
        )
    }

    private func upsertProgress(_ progress: HabitOccurrence.ProgressData, occurrenceId: UUID, in context: NSManagedObjectContext) {
        let request = NSFetchRequest<ProgressLocal>(entityName: "ProgressLocal")
        request.fetchLimit = 1
        request.predicate = NSPredicate(format: "id == %@", progress.id as CVarArg)
        let row = (try? context.fetch(request).first) ?? ProgressLocal(context: context)
        row.id = progress.id
        row.occurrenceId = occurrenceId
        row.value = progress.value
        row.unit = progress.unit.rawValue
        row.completed = progress.completed
        row.completedAt = progress.completedAt
        row.isSkipped = progress.isSkipped
        row.updatedAt = progress.updatedAt
    }
}
