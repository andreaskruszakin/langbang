import Supabase
import Foundation

public final class RemoteHabitRepository: HabitRepositoryProtocol {
    private let client: SupabaseClient
    
    public init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - Standard Habit CRUD

    public func fetchHabit(id: UUID) async throws -> Habit {
        do {
            async let rowTask: HabitFullRow = {
                DBCallCounter.increment()
                return try await client
                    .from("v_habits_full")
                    .select()
                    .eq("id", value: id.uuidString.lowercased())
                    .single()
                    .execute()
                    .value
            }()
            async let rulesTask = fetchRecurrenceRulesMap(habitIds: [id])

            let (row, rulesByHabitId) = try await (rowTask, rulesTask)
            return HabitMapper.toDomain(row, recurrenceRules: rulesByHabitId[id])
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchHabits(ids: [UUID]) async throws -> [Habit] {
        guard !ids.isEmpty else { return [] }
        do {
            async let rowsTask: [HabitFullRow] = {
                DBCallCounter.increment()
                return try await client
                    .from("v_habits_full")
                    .select()
                    .in("id", values: ids.map { $0.uuidString.lowercased() })
                    .execute()
                    .value
            }()
            async let rulesTask = fetchRecurrenceRulesMap(habitIds: ids)

            let (rows, rulesByHabitId) = try await (rowsTask, rulesTask)
            return rows.map { HabitMapper.toDomain($0, recurrenceRules: rulesByHabitId[$0.id]) }
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchHabits(userId: UUID) async throws -> [Habit] {
        do {
            DBCallCounter.increment()
            let ownedRows: [HabitFullRow] = try await client
                .from("v_habits_full")
                .select()
                .eq("user_id", value: userId.uuidString.lowercased())
                .execute()
                .value

            struct BuddyHabitIdRow: Decodable {
                let habit_id: UUID
            }

            DBCallCounter.increment()
            let buddyRows: [BuddyHabitIdRow] = try await client
                .from("habit_buddies")
                .select("habit_id")
                .eq("buddy_user_id", value: userId.uuidString.lowercased())
                .execute()
                .value

            let buddyHabitIds = Array(Set(buddyRows.map(\.habit_id)))

            var allRows = ownedRows
            if buddyHabitIds.isEmpty == false {
                DBCallCounter.increment()
                let sharedRows: [HabitFullRow] = try await client
                    .from("v_habits_full")
                    .select()
                    .in("id", values: buddyHabitIds.map { $0.uuidString.lowercased() })
                    .execute()
                    .value
                allRows.append(contentsOf: sharedRows)
            }

            var seen = Set<UUID>()
            let dedupedRows = allRows.filter { seen.insert($0.id).inserted }
            let rulesByHabitId = try await fetchRecurrenceRulesMap(habitIds: dedupedRows.map(\.id))
            return dedupedRows.map { HabitMapper.toDomain($0, recurrenceRules: rulesByHabitId[$0.id]) }
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchCachedHabitCount(userId: UUID) async -> Int? {
        _ = userId
        return nil
    }

    public func createHabit(_ item: Habit) async throws -> Habit {
        let insert = PublicSchema.HabitsInsert(
            createdAt: nil,
            emoji: item.emoji,
            frequencyType: PublicSchema.FrequencyType(rawValue: item.recurrence.frequency.rawValue) ?? .daily,
            habitType: PublicSchema.HabitType(rawValue: item.habitType.rawValue),
            id: item.id,
            timezone: item.timezone,
            title: item.title,
            updatedAt: nil,
            userId: item.userId,
            visibility: item.visibility.rawValue,
            visionGroupId: item.visionGroupId
        )
        do {
            DBCallCounter.increment()
            _ = try await client.from("habits").insert(insert).execute()
            return try await fetchHabit(id: item.id)
        } catch {
            throw error.asDomainError
        }
    }

    public func deleteHabit(id: UUID) async throws {
        let habitIdStr = id.uuidString.lowercased()
        do {
            DBCallCounter.increment()
            _ = try? await client.from("habit_occurrences").delete().eq("habit_id", value: habitIdStr).execute()
            DBCallCounter.increment()
            _ = try? await client.from("habit_recurrence_days").delete().eq("habit_id", value: habitIdStr).execute()
            DBCallCounter.increment()
            _ = try? await client.from("habit_recurrences").delete().eq("habit_id", value: habitIdStr).execute()
            DBCallCounter.increment()
            _ = try? await client.from("habit_schedule").delete().eq("habit_id", value: habitIdStr).execute()
            DBCallCounter.increment()
            _ = try? await client.from("habit_timer").delete().eq("habit_id", value: habitIdStr).execute()
            DBCallCounter.increment()
            _ = try? await client.from("habit_track_goal").delete().eq("habit_id", value: habitIdStr).execute()
            DBCallCounter.increment()
            _ = try? await client.from("habit_reminders").delete().eq("habit_id", value: habitIdStr).execute()
            DBCallCounter.increment()
            try await client.from("habits").delete().eq("id", value: habitIdStr).execute()
        } catch {
            throw error.asDomainError
        }
    }

    // MARK: - Specialized Blocking Query

    public func fetchHabitsWithBlocks(userId: UUID) async throws -> [(habit: Habit, blocks: [HabitBlock])] {
        do {
            DBCallCounter.increment()
            let rows: [HabitFullWithBlocksRow] = try await client
                .from("v_habits_full_with_blocks")
                .select()
                .eq("user_id", value: userId.uuidString.lowercased())
                .execute()
                .value
            let rulesByHabitId = try await fetchRecurrenceRulesMap(habitIds: rows.map(\.id))
            return rows.map { row in
                let habit = HabitMapper.toDomain(row, recurrenceRules: rulesByHabitId[row.id])
                let habitBlocks = row.blocks.map { HabitBlockMapper.toDomain($0) }
                return (habit: habit, blocks: habitBlocks)
            }
        } catch {
            throw error.asDomainError
        }
    }

    // MARK: - Standard Habit Occurrence CRUD

    public func fetchHabitOccurrence(id: UUID) async throws -> HabitOccurrence {
        do {
            let dto: PublicSchema.HabitOccurrencesSelect = try await client
                .from("habit_occurrences")
                .select()
                .eq("id", value: id.uuidString.lowercased())
                .single()
                .execute()
                .value
            return HabitOccurrenceMapper.toDomain(dto)
        } catch {
            logSupabaseError(error, context: "fetchHabitOccurrence(id)")
            throw error.asDomainError
        }
    }

    public func fetchHabitOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence] {
        do {
            let rows: [HabitOccurrenceRow] = try await client
                .from("v_habit_occurrences_progress_actor")
                .select()
                .eq("habit_id", value: habitId.uuidString.lowercased())
                .eq("day_key", value: dayKey)
                .execute()
                .value
            return rows.map { HabitOccurrenceMapper.toDomain($0) }
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        do {
            let rows: [HabitOccurrenceRow] = try await client
                .from("v_habit_occurrences_progress_actor")
                .select()
                .eq("habit_id", value: habitId.uuidString.lowercased())
                .gte("day_key", value: fromDayKey)
                .lte("day_key", value: toDayKey)
                .execute()
                .value
            return rows.map { HabitOccurrenceMapper.toDomain($0) }
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        do {
            let rows: [HabitOccurrenceRow] = try await client
                .from("v_habit_occurrences_progress_actor")
                .select()
                .eq("user_id", value: userId.uuidString.lowercased())
                .gte("day_key", value: fromDayKey)
                .lte("day_key", value: toDayKey)
                .execute()
                .value
            return rows.map { HabitOccurrenceMapper.toDomain($0) }
        } catch {
            throw error.asDomainError
        }
    }

    public func createHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence {
        let insert = PublicSchema.HabitOccurrencesInsert(
            dayKey: item.dayKey,
            endAt: item.endAt.map { AppFormatters.iso8601.string(from: $0) },
            habitId: item.habitId,
            id: item.id,
            startAt: item.startAt.map { AppFormatters.iso8601.string(from: $0) },
            updatedAt: nil
        )
        do {
            let dto: PublicSchema.HabitOccurrencesSelect = try await client.from("habit_occurrences").insert(insert).select().single().execute().value
            return HabitOccurrenceMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func updateHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence {
        let update = PublicSchema.HabitOccurrencesUpdate(
            dayKey: item.dayKey,
            endAt: item.endAt.map { AppFormatters.iso8601.string(from: $0) },
            habitId: item.habitId,
            id: nil,
            startAt: item.startAt.map { AppFormatters.iso8601.string(from: $0) },
            updatedAt: nil
        )
        do {
            let dto: PublicSchema.HabitOccurrencesSelect = try await client.from("habit_occurrences").update(update).eq("id", value: item.id.uuidString.lowercased()).select().single().execute().value
            return HabitOccurrenceMapper.toDomain(dto)
        } catch {
            logSupabaseError(error, context: "updateHabitOccurrence(item)")
            throw error.asDomainError
        }
    }

    public func deleteHabitOccurrence(id: UUID) async throws {
        do {
            _ = try await client.from("habit_occurrences").delete().eq("id", value: id.uuidString.lowercased()).execute()
        } catch {
            throw error.asDomainError
        }
    }

    // MARK: - Standard Habit Progress CRUD

    public func fetchHabitProgress(id: UUID) async throws -> HabitOccurrence.ProgressData {
        do {
            let dto: PublicSchema.HabitProgressSelect = try await client
                .from("habit_progress")
                .select()
                .eq("id", value: id.uuidString.lowercased())
                .single()
                .execute()
                .value
            
            return HabitOccurrence.ProgressData(
                id: dto.id,
                value: NSDecimalNumber(decimal: dto.value).doubleValue,
                unit: ProgressUnit(rawValue: dto.unit.rawValue) ?? .reps,
                completed: dto.completed,
                completedAt: dto.completedAt?.iso8601ToDate(),
                isSkipped: dto.isSkipped,
                updatedAt: dto.updatedAt.iso8601ToDateOrNow()
            )
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchHabitProgress(occurrenceId: UUID) async throws -> [HabitOccurrence.ProgressData] {
        do {
            let dtos: [PublicSchema.HabitProgressSelect] = try await client
                .from("habit_progress")
                .select()
                .eq("occurrence_id", value: occurrenceId.uuidString.lowercased())
                .execute()
                .value
            
            return dtos.map { dto in
                HabitOccurrence.ProgressData(
                    id: dto.id,
                    value: NSDecimalNumber(decimal: dto.value).doubleValue,
                    unit: ProgressUnit(rawValue: dto.unit.rawValue) ?? .reps,
                    completed: dto.completed,
                    completedAt: dto.completedAt?.iso8601ToDate(),
                    isSkipped: dto.isSkipped,
                    updatedAt: dto.updatedAt.iso8601ToDateOrNow()
                )
            }
        } catch {
            throw error.asDomainError
        }
    }

    public func createHabitProgress(_ item: HabitOccurrence.ProgressData, occurrenceId: UUID) async throws -> HabitOccurrence.ProgressData {
        let insert = PublicSchema.HabitProgressInsert(
            completed: item.completed,
            completedAt: item.completedAt.map { AppFormatters.iso8601.string(from: $0) },
            id: item.id,
            isSkipped: item.isSkipped,
            occurrenceId: occurrenceId,
            unit: PublicSchema.ProgressUnit(rawValue: item.unit.rawValue) ?? .reps,
            updatedAt: nil,
            value: Decimal(item.value)
        )
        let dto: PublicSchema.HabitProgressSelect = try await client.from("habit_progress").insert(insert).select().single().execute().value
        return try await fetchHabitProgress(id: dto.id)
    }

    public func updateHabitProgress(_ item: HabitOccurrence.ProgressData) async throws -> HabitOccurrence.ProgressData {
        let update = PublicSchema.HabitProgressUpdate(
            completed: item.completed,
            completedAt: item.completedAt.map { AppFormatters.iso8601.string(from: $0) },
            id: nil,
            isSkipped: item.isSkipped,
            occurrenceId: nil,
            unit: PublicSchema.ProgressUnit(rawValue: item.unit.rawValue) ?? .reps,
            updatedAt: nil,
            value: Decimal(item.value)
        )
        let dto: PublicSchema.HabitProgressSelect = try await client.from("habit_progress").update(update).eq("id", value: item.id.uuidString.lowercased()).select().single().execute().value
        return try await fetchHabitProgress(id: dto.id)
    }

    public func deleteHabitProgress(id: UUID) async throws {
        _ = try await client.from("habit_progress").delete().eq("id", value: id.uuidString.lowercased()).execute()
    }

    public func deleteHabitProgress(occurrenceId: UUID) async throws {
        _ = try await client.from("habit_progress").delete().eq("occurrence_id", value: occurrenceId.uuidString.lowercased()).execute()
    }

    // MARK: - Standard Habit Block CRUD

    public func fetchHabitBlocks(habitId: UUID) async throws -> [HabitBlock] {
        do {
            let dtos: [PublicSchema.HabitBlocksSelect] = try await client.from("habit_blocks").select().eq("habit_id", value: habitId.uuidString.lowercased()).execute().value
            return dtos.map { HabitBlockMapper.toDomain($0) }
        } catch {
            throw error.asDomainError
        }
    }

    public func createHabitBlock(_ item: HabitBlock) async throws -> HabitBlock {
        do {
            let insert = PublicSchema.HabitBlocksInsert(active: item.active, createdAt: nil, habitId: item.habitId, id: item.id, identifiers: try AnyJSON(item.identifiers), itemType: item.itemType, updatedAt: nil)
            let dto: PublicSchema.HabitBlocksSelect = try await client.from("habit_blocks").insert(insert).select().single().execute().value
            return HabitBlockMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func updateHabitBlock(_ item: HabitBlock) async throws -> HabitBlock {
        do {
            let update = PublicSchema.HabitBlocksUpdate(active: item.active, createdAt: nil, habitId: nil, id: nil, identifiers: try AnyJSON(item.identifiers), itemType: nil, updatedAt: nil)
            let dto: PublicSchema.HabitBlocksSelect = try await client.from("habit_blocks").update(update).eq("id", value: item.id.uuidString.lowercased()).select().single().execute().value
            return HabitBlockMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func deleteHabitBlock(habitId: UUID, itemType: String?) async throws {
        do {
            var query = client.from("habit_blocks").delete().eq("habit_id", value: habitId.uuidString.lowercased())
            if let itemType = itemType { query = query.eq("item_type", value: itemType) }
            _ = try await query.execute()
        } catch {
            throw error.asDomainError
        }
    }

    // MARK: - Standard Habit Component CRUD

    public func fetchHabitTrackGoal(habitId: UUID) async throws -> Habit.TrackGoalData? {
        do {
            DBCallCounter.increment()
            let dtos: [PublicSchema.HabitTrackGoalSelect] = try await client.from("habit_track_goal").select().eq("habit_id", value: habitId.uuidString.lowercased()).execute().value
            return dtos.first.map { HabitMapper.toDomain($0) }
        } catch {
            throw error.asDomainError
        }
    }

    public func createHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData {
        do {
            let insert = PublicSchema.HabitTrackGoalInsert(goalUnit: item.goalUnit, goalValue: Int32(item.goalValue), habitId: habitId)
            DBCallCounter.increment()
            let dto: PublicSchema.HabitTrackGoalSelect = try await client.from("habit_track_goal").insert(insert).select().single().execute().value
            return HabitMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func updateHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData {
        do {
            let update = PublicSchema.HabitTrackGoalUpdate(goalUnit: item.goalUnit, goalValue: Int32(item.goalValue), habitId: nil)
            DBCallCounter.increment()
            let dto: PublicSchema.HabitTrackGoalSelect = try await client.from("habit_track_goal").update(update).eq("habit_id", value: habitId.uuidString.lowercased()).select().single().execute().value
            return HabitMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func deleteHabitTrackGoal(habitId: UUID) async throws {
        do {
            DBCallCounter.increment()
            _ = try await client.from("habit_track_goal").delete().eq("habit_id", value: habitId.uuidString.lowercased()).execute()
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchHabitSchedule(habitId: UUID) async throws -> Habit.ScheduleData? {
        do {
            DBCallCounter.increment()
            let dtos: [PublicSchema.HabitScheduleSelect] = try await client.from("habit_schedule").select().eq("habit_id", value: habitId.uuidString.lowercased()).execute().value
            return dtos.first.flatMap { HabitMapper.toDomain($0) }
        } catch {
            throw error.asDomainError
        }
    }

    public func createHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData {
        do {
            let insert = PublicSchema.HabitScheduleInsert(fromTime: item.fromTime.asString, habitId: habitId, toTime: item.toTime.asString)
            DBCallCounter.increment()
            let dto: PublicSchema.HabitScheduleSelect = try await client.from("habit_schedule").insert(insert).select().single().execute().value
            return HabitMapper.toDomain(dto) ?? item
        } catch {
            throw error.asDomainError
        }
    }

    public func updateHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData {
        do {
            let update = PublicSchema.HabitScheduleUpdate(fromTime: item.fromTime.asString, habitId: nil, toTime: item.toTime.asString)
            DBCallCounter.increment()
            let dto: PublicSchema.HabitScheduleSelect = try await client.from("habit_schedule").update(update).eq("habit_id", value: habitId.uuidString.lowercased()).select().single().execute().value
            return HabitMapper.toDomain(dto) ?? item
        } catch {
            throw error.asDomainError
        }
    }

    public func deleteHabitSchedule(habitId: UUID) async throws {
        do {
            DBCallCounter.increment()
            _ = try await client.from("habit_schedule").delete().eq("habit_id", value: habitId.uuidString.lowercased()).execute()
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchHabitTimer(habitId: UUID) async throws -> Habit.TimerData? {
        DBCallCounter.increment()
        let dtos: [PublicSchema.HabitTimerSelect] = try await client.from("habit_timer").select().eq("habit_id", value: habitId.uuidString.lowercased()).execute().value
        return dtos.first.map { HabitMapper.toDomain($0) }
    }

    public func createHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData {
        let insert = PublicSchema.HabitTimerInsert(durationSeconds: Int32(item.durationSeconds), habitId: habitId)
        DBCallCounter.increment()
        let dto: PublicSchema.HabitTimerSelect = try await client.from("habit_timer").insert(insert).select().single().execute().value
        return HabitMapper.toDomain(dto)
    }

    public func updateHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData {
        let update = PublicSchema.HabitTimerUpdate(durationSeconds: Int32(item.durationSeconds), habitId: nil)
        DBCallCounter.increment()
        let dto: PublicSchema.HabitTimerSelect = try await client.from("habit_timer").update(update).eq("habit_id", value: habitId.uuidString.lowercased()).select().single().execute().value
        return HabitMapper.toDomain(dto)
    }

    public func deleteHabitTimer(habitId: UUID) async throws {
        DBCallCounter.increment()
        _ = try await client.from("habit_timer").delete().eq("habit_id", value: habitId.uuidString.lowercased()).execute()
    }

    public func fetchHabitRecurrence(habitId: UUID) async throws -> Habit.RecurrenceData? {
        DBCallCounter.increment()
        let dtos: [PublicSchema.HabitRecurrencesSelect] = try await client.from("habit_recurrences").select().eq("habit_id", value: habitId.uuidString.lowercased()).execute().value
        guard let dto = dtos.first else { return nil }
        DBCallCounter.increment()
        let days: [PublicSchema.HabitRecurrenceDaysSelect] = try await client.from("habit_recurrence_days").select().eq("habit_id", value: habitId.uuidString.lowercased()).execute().value
        return HabitMapper.toDomain(dto, days: days)
    }

    public func createHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws -> Habit.RecurrenceData {
        let insert = PublicSchema.HabitRecurrencesInsert(
            frequency: PublicSchema.FrequencyType(rawValue: item.frequency.rawValue) ?? .daily,
            habitId: habitId,
            rules: recurrenceRulesJSON(for: item),
            updatedAt: nil
        )
        DBCallCounter.increment()
        _ = try await client.from("habit_recurrences").insert(insert).execute()
        try await replaceHabitRecurrenceDays(habitId: habitId, dows: item.days.sorted().map { Int16($0) })
        return try await fetchHabitRecurrence(habitId: habitId) ?? item
    }

    public func updateHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws {
        let upsert = PublicSchema.HabitRecurrencesInsert(
            frequency: PublicSchema.FrequencyType(rawValue: item.frequency.rawValue) ?? .daily,
            habitId: habitId,
            rules: recurrenceRulesJSON(for: item),
            updatedAt: nil
        )
        DBCallCounter.increment()
        _ = try await client
            .from("habit_recurrences")
            .upsert(upsert, onConflict: "habit_id")
            .execute()
        try await replaceHabitRecurrenceDays(habitId: habitId, dows: item.days.sorted().map { Int16($0) })
    }

    public func deleteHabitRecurrence(habitId: UUID) async throws {
        DBCallCounter.increment()
        _ = try await client.from("habit_recurrence_days").delete().eq("habit_id", value: habitId.uuidString.lowercased()).execute()
        DBCallCounter.increment()
        _ = try await client.from("habit_recurrences").delete().eq("habit_id", value: habitId.uuidString.lowercased()).execute()
    }

    public func fetchHabitReminders(habitId: UUID) async throws -> [Habit.ReminderData] {
        DBCallCounter.increment()
        let dtos: [PublicSchema.HabitRemindersSelect] = try await client.from("habit_reminders").select().eq("habit_id", value: habitId.uuidString.lowercased()).execute().value
        return dtos.compactMap { HabitMapper.toDomain($0) }
    }

    public func createHabitReminder(_ item: Habit.ReminderData, habitId: UUID) async throws -> Habit.ReminderData {
        let insert = PublicSchema.HabitRemindersInsert(atTime: item.atTime.asString, enabled: item.enabled, habitId: habitId, id: item.id)
        DBCallCounter.increment()
        let dto: PublicSchema.HabitRemindersSelect = try await client.from("habit_reminders").insert(insert).select().single().execute().value
        return HabitMapper.toDomain(dto) ?? item
    }

    public func updateHabitReminder(_ item: Habit.ReminderData) async throws -> Habit.ReminderData {
        let update = PublicSchema.HabitRemindersUpdate(atTime: item.atTime.asString, enabled: item.enabled, habitId: nil, id: nil)
        DBCallCounter.increment()
        let dto: PublicSchema.HabitRemindersSelect = try await client.from("habit_reminders").update(update).eq("id", value: item.id.uuidString.lowercased()).select().single().execute().value
        return HabitMapper.toDomain(dto) ?? item
    }

    public func deleteHabitReminder(id: UUID) async throws {
        DBCallCounter.increment()
        _ = try await client.from("habit_reminders").delete().eq("id", value: id.uuidString.lowercased()).execute()
    }

    public func deleteHabitReminders(habitId: UUID) async throws {
        DBCallCounter.increment()
        _ = try await client.from("habit_reminders").delete().eq("habit_id", value: habitId.uuidString.lowercased()).execute()
    }

    // MARK: - Standardized Query Methods (Domain Models)

    public func fetchHabitCompletions(userId: UUID, upToDayKey: String?) async throws -> [HabitCompletion] {
        var query = client
            .from("v_habit_occurrences_progress_actor")
            .select("day_key")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("completed", value: true)
        if let upToDayKey = upToDayKey {
            query = query.lte("day_key", value: upToDayKey)
        }
        let response = try await query.execute()
        struct DayKeyRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([DayKeyRow].self, from: response.data)
        return rows.map { HabitCompletion(dayKey: $0.day_key) }
    }

    public func fetchHabitCompletions(habitId: UUID) async throws -> [HabitCompletion] {
        let response = try await client
            .from("v_habit_occurrences_progress_actor")
            .select("day_key")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("completed", value: true)
            .execute()
        struct DayKeyRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([DayKeyRow].self, from: response.data)
        return rows.map { HabitCompletion(dayKey: $0.day_key) }
    }

    public func fetchHabitSkips(habitId: UUID) async throws -> [HabitSkip] {
        let response = try await client
            .from("v_habit_occurrences_progress_actor")
            .select("day_key")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("is_skipped", value: true)
            .execute()
        struct DayKeyRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([DayKeyRow].self, from: response.data)
        return rows.map { HabitSkip(dayKey: $0.day_key) }
    }

    public func fetchHabitStats(userId: UUID) async throws -> HabitStats {
        let response = try await client.rpc("habits_done_today", params: ["user_uuid": userId.uuidString.lowercased()]).execute()
        if let dict = try JSONSerialization.jsonObject(with: response.data) as? [[String: Any]], 
           let value = dict.first?["habits_done_today"] as? Int { 
            return HabitStats(habitsDoneToday: value) 
        }
        return HabitStats(habitsDoneToday: 0)
    }

    public func fetchHabitCount(userId: UUID, visionGroupId: UUID) async throws -> Int {
        let res = try await client.from("habits").select("id", head: true, count: .exact).eq("user_id", value: userId.uuidString.lowercased()).eq("vision_group_id", value: visionGroupId.uuidString.lowercased()).execute()
        return res.count ?? 0
    }

    // MARK: - Buddy Up

    public func fetchHabitBuddies(habitIds: [UUID]) async throws -> [UUID: HabitFriend] {
        guard !habitIds.isEmpty else { return [:] }

        do {
            let rows: [HabitBuddyRow] = try await client
                .from("v_habit_buddies")
                .select("habit_id,buddy_user_id,buddy_name,buddy_avatar_url")
                .in("habit_id", values: habitIds.map { $0.uuidString.lowercased() })
                .execute()
                .value

            var buddiesByHabit: [UUID: HabitFriend] = [:]
            buddiesByHabit.reserveCapacity(rows.count)

            for row in rows {
                guard buddiesByHabit[row.habitId] == nil else { continue }
                buddiesByHabit[row.habitId] = HabitFriend(
                    id: row.buddyUserId,
                    name: row.buddyName,
                    avatarURL: row.buddyAvatarURL.flatMap(URL.init(string:))
                )
            }

            return buddiesByHabit
        } catch {
            throw error.asDomainError
        }
    }

    public func upsertHabitBuddy(habitId: UUID, buddyId: UUID) async throws -> HabitFriend {
        struct HabitBuddyUpsert: Encodable {
            let habit_id: String
            let buddy_user_id: String
        }

        let payload = HabitBuddyUpsert(
            habit_id: habitId.uuidString.lowercased(),
            buddy_user_id: buddyId.uuidString.lowercased()
        )

        do {
            _ = try await client
                .from("habit_buddies")
                .upsert(payload, onConflict: "habit_id")
                .execute()

            let rows: [HabitBuddyRow] = try await client
                .from("v_habit_buddies")
                .select("habit_id,buddy_user_id,buddy_name,buddy_avatar_url")
                .eq("habit_id", value: habitId.uuidString.lowercased())
                .limit(1)
                .execute()
                .value

            if let row = rows.first {
                return HabitFriend(
                    id: row.buddyUserId,
                    name: row.buddyName,
                    avatarURL: row.buddyAvatarURL.flatMap(URL.init(string:))
                )
            }

            return HabitFriend(id: buddyId, name: "Buddy", avatarURL: nil)
        } catch {
            throw error.asDomainError
        }
    }

    public func deleteHabitBuddy(habitId: UUID) async throws {
        do {
            _ = try await client
                .from("habit_buddies")
                .delete()
                .eq("habit_id", value: habitId.uuidString.lowercased())
                .execute()
        } catch {
            throw error.asDomainError
        }
    }

    public func createHabitBuddyInvite(habitId: UUID, inviteeUserId: UUID) async throws {
        struct HabitBuddyInviteUpsert: Encodable {
            let habit_id: String
            let invitee_user_id: String
            let status: String
        }

        let payload = HabitBuddyInviteUpsert(
            habit_id: habitId.uuidString.lowercased(),
            invitee_user_id: inviteeUserId.uuidString.lowercased(),
            status: HabitBuddyInviteStatus.pending.rawValue
        )

        do {
            _ = try await client
                .from("habit_buddy_invites")
                .upsert(payload, onConflict: "habit_id")
                .execute()
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchIncomingHabitBuddyInvites(userId: UUID) async throws -> [HabitBuddyInvite] {
        do {
            let rows: [HabitBuddyInviteIncomingRow] = try await client
                .from("v_habit_buddy_invites_incoming")
                .select("invite_id,habit_id,habit_title,invitee_user_id,inviter_user_id,inviter_username,inviter_display_name,inviter_avatar_url,inviter_is_premium,status,created_at")
                .eq("invitee_user_id", value: userId.uuidString.lowercased())
                .eq("status", value: HabitBuddyInviteStatus.pending.rawValue)
                .order("created_at", ascending: false)
                .execute()
                .value

            return rows.map { row in
                HabitBuddyInvite(
                    id: row.inviteId,
                    habitId: row.habitId,
                    habitTitle: row.habitTitle,
                    inviterUserId: row.inviterUserId,
                    inviterUsername: row.inviterUsername,
                    inviterDisplayName: row.inviterDisplayName,
                    inviterAvatarURL: row.inviterAvatarURL.flatMap(URL.init(string:)),
                    inviterIsPremium: row.inviterIsPremium,
                    status: HabitBuddyInviteStatus(rawValue: row.status) ?? .pending,
                    createdAt: row.createdAt.iso8601ToDateOrNow()
                )
            }
        } catch {
            throw error.asDomainError
        }
    }

    public func acceptHabitBuddyInvite(inviteId: UUID) async throws {
        struct AcceptInviteParams: Encodable {
            let p_invite_id: String
        }

        do {
            let params = AcceptInviteParams(p_invite_id: inviteId.uuidString.lowercased())
            _ = try await client.rpc("accept_habit_buddy_invite", params: params).execute()
        } catch {
            throw error.asDomainError
        }
    }

    public func declineHabitBuddyInvite(inviteId: UUID) async throws {
        struct HabitBuddyInviteUpdate: Encodable {
            let status: String
            let responded_at: String
        }

        let update = HabitBuddyInviteUpdate(
            status: HabitBuddyInviteStatus.declined.rawValue,
            responded_at: AppFormatters.iso8601.string(from: Date.now)
        )

        do {
            _ = try await client
                .from("habit_buddy_invites")
                .update(update)
                .eq("id", value: inviteId.uuidString.lowercased())
                .eq("status", value: HabitBuddyInviteStatus.pending.rawValue)
                .execute()
        } catch {
            throw error.asDomainError
        }
    }

    // MARK: - Specialized Methods (Pillar Verbs Only)

    public func createHabit(from draft: HabitDraft, userId: UUID, habitId: UUID) async throws -> UUID {
        var payload = makePayload(from: draft, userId: userId, habitId: habitId)
        payload["id"] = AnyCodable(habitId.uuidString)
        do {
            DBCallCounter.increment()
            _ = try await client.from("habits").insert(payload).execute()
            return habitId
        } catch {
            throw error.asDomainError
        }
    }

    public func updateHabit(id: UUID, from draft: HabitDraft) async throws {
        let payload = makeUpdatePayload(from: draft)
        do {
            DBCallCounter.increment()
            _ = try await client.from("habits").update(payload).eq("id", value: id.uuidString.lowercased()).execute()
        } catch {
            throw error.asDomainError
        }
    }

    private func makePayload(from draft: HabitDraft, userId: UUID, habitId: UUID) -> [String: AnyCodable] {
        return [
            "id": AnyCodable(habitId.uuidString),
            "user_id": AnyCodable(userId.uuidString),
            "title": AnyCodable(draft.name),
            "emoji": AnyCodable(draft.emoji ?? HabitDraft.defaultEmoji),
            "frequency_type": AnyCodable(frequencyType(from: draft)),
            "timezone": AnyCodable(draft.timezone ?? TimeZone.current.identifier),
            "vision_group_id": AnyCodable((draft.visionId?.uuidString) as Any)
        ]
    }

    private func makeUpdatePayload(from draft: HabitDraft) -> [String: AnyCodable] {
        return [
            "title": AnyCodable(draft.name),
            "emoji": AnyCodable(draft.emoji ?? HabitDraft.defaultEmoji),
            "frequency_type": AnyCodable(frequencyType(from: draft)),
            "timezone": AnyCodable(draft.timezone ?? TimeZone.current.identifier),
            "vision_group_id": AnyCodable((draft.visionId?.uuidString) as Any),
            "habit_type": AnyCodable(draft.type.rawValue)
        ]
    }

    private func frequencyType(from draft: HabitDraft) -> String {
        if let weeklyTarget = draft.frequencyPerWeekTarget, weeklyTarget > 0 {
            return "weekly"
        }
        return frequencyType(from: draft.selectedDays)
    }

    private func frequencyType(from days: Set<Int>) -> String {
        if days.isEmpty { return "none" }
        if days.count == 7 { return "daily" }
        let weekdays: Set<Int> = [1, 2, 3, 4, 5]
        let weekends: Set<Int> = [6, 7]
        if days == weekdays { return "weekdays" }
        if days == weekends { return "weekends" }
        if days.count == 1 { return "weekly" }
        return "custom"
    }

    private func recurrenceRulesJSON(for recurrence: Habit.RecurrenceData) -> AnyJSON? {
        guard let target = recurrence.timesPerWeekTarget, target > 0 else { return nil }
        struct RecurrenceRulesDTO: Codable {
            let timesPerWeekTarget: Int

            enum CodingKeys: String, CodingKey {
                case timesPerWeekTarget = "times_per_week_target"
            }
        }
        return try? AnyJSON(RecurrenceRulesDTO(timesPerWeekTarget: target))
    }

    private func fetchRecurrenceRulesMap(habitIds: [UUID]) async throws -> [UUID: AnyJSON] {
        guard !habitIds.isEmpty else { return [:] }

        struct HabitRecurrenceRuleRow: Decodable {
            let habit_id: UUID
            let rules: AnyJSON?
        }

        DBCallCounter.increment()
        let rows: [HabitRecurrenceRuleRow] = try await client
            .from("habit_recurrences")
            .select("habit_id, rules")
            .in("habit_id", values: habitIds.map { $0.uuidString.lowercased() })
            .execute()
            .value

        return rows.reduce(into: [UUID: AnyJSON]()) { partialResult, row in
            if let rules = row.rules {
                partialResult[row.habit_id] = rules
            }
        }
    }

    public func updateHabits(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int {
        struct UpdateVision: Encodable { let vision_group_id: String }
        do {
            let res = try await client.from("habits").update(UpdateVision(vision_group_id: toNewVisionId.uuidString.lowercased())).eq("user_id", value: userId.uuidString.lowercased()).eq("vision_group_id", value: fromOldVisionId.uuidString.lowercased()).select("id").execute()
            let affected = try JSONDecoder.tv().decode([[String: String]].self, from: res.data)
            return affected.count
        } catch {
            throw error.asDomainError
        }
    }

    public func updateHabitProgress(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool, isSkipped: Bool) async throws {
        struct UpsertProgParams: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_value: Double
            let p_unit: String
            let p_completed: Bool
            let p_is_skipped: Bool
        }
        let params = UpsertProgParams(
            p_habit_id: habitId.uuidString.lowercased(),
            p_day_key: dayKey,
            p_value: value,
            p_unit: unit,
            p_completed: completed,
            p_is_skipped: isSkipped
        )
        do {
            _ = try await client.rpc("upsert_habit_progress_actor", params: params).execute()
        } catch {
            throw error.asDomainError
        }
    }

    public func updateHabitProgress(id: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> HabitOccurrence.ProgressData {
        let update = PublicSchema.HabitProgressUpdate(
            completed: completed,
            completedAt: completedAt,
            id: nil,
            isSkipped: nil,
            occurrenceId: nil,
            unit: PublicSchema.ProgressUnit(rawValue: unit),
            updatedAt: nil,
            value: Decimal(value)
        )
        do {
            let dto: PublicSchema.HabitProgressSelect = try await client.from("habit_progress").update(update).eq("id", value: id.uuidString.lowercased()).select().single().execute().value
            return try await fetchHabitProgress(id: dto.id)
        } catch {
            throw error.asDomainError
        }
    }

    public func createHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> HabitOccurrence.ProgressData {
        guard let progressUnit = PublicSchema.ProgressUnit(rawValue: unit) else {
             throw DomainError.invalidPayload
        }
        let insert = PublicSchema.HabitProgressInsert(
            completed: completed,
            completedAt: completedAt,
            id: UUID(),
            isSkipped: false,
            occurrenceId: occurrenceId,
            unit: progressUnit,
            updatedAt: nil,
            value: Decimal(value)
        )
        do {
            let dto: PublicSchema.HabitProgressSelect = try await client.from("habit_progress").insert(insert).select().single().execute().value
            return try await fetchHabitProgress(id: dto.id)
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        do {
            let response = try await client.from("habit_occurrences").select("id").eq("habit_id", value: habitId.uuidString.lowercased()).eq("day_key", value: dayKey).limit(1).execute()
            struct Row: Decodable { let id: UUID }
            let rows = try JSONDecoder.tv().decode([Row].self, from: response.data)
            return rows.first?.id
        } catch {
            throw error.asDomainError
        }
    }

    public func getOrCreateOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence {
        let normalizedKey = dayKey.trimmed
        struct InsertOcc: Encodable { let habit_id: String; let day_key: String }
        let payload = InsertOcc(habit_id: habitId.uuidString.lowercased(), day_key: normalizedKey)
        do {
            let res = try await client.from("habit_occurrences").upsert(payload, onConflict: "habit_id,day_key").select("id").single().execute()
            struct Row: Decodable { let id: UUID }
            let id = try JSONDecoder.tv().decode(Row.self, from: res.data).id
            return try await fetchHabitOccurrence(id: id)
        } catch {
            throw error.asDomainError
        }
    }

    public func createHabitOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence {
        return try await getOrCreateOccurrence(habitId: habitId, dayKey: dayKey)
    }

    public func createHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date?) async throws -> HabitOccurrence {
        let normalizedKey = DayKeyUtils.sanitize(dayKey)
        struct InsertOcc: Encodable { let habit_id: String; let day_key: String; let start_at: String? }
        let payload = InsertOcc(habit_id: habitId.uuidString.lowercased(), day_key: normalizedKey, start_at: startAt.map { AppFormatters.iso8601.string(from: $0) })
        do {
            let dto: PublicSchema.HabitOccurrencesSelect = try await client.from("habit_occurrences").upsert(payload, onConflict: "habit_id,day_key").select().single().execute().value
            return HabitOccurrenceMapper.toDomain(dto)
        } catch {
            logSupabaseError(error, context: "createHabitOccurrence(startAt)")
            throw error.asDomainError
        }
    }

    public func updateHabitOccurrence(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrence {
        let update = PublicSchema.HabitOccurrencesUpdate(
            dayKey: nil,
            endAt: endAt.map { AppFormatters.iso8601.string(from: $0) },
            habitId: nil,
            id: nil,
            startAt: startAt.map { AppFormatters.iso8601.string(from: $0) },
            updatedAt: nil
        )
        do {
            let dto: PublicSchema.HabitOccurrencesSelect = try await client.from("habit_occurrences").update(update).eq("id", value: id.uuidString.lowercased()).select().single().execute().value
            return HabitOccurrenceMapper.toDomain(dto)
        } catch {
            logSupabaseError(error, context: "updateHabitOccurrence(id)")
            throw error.asDomainError
        }
    }

    public func fetchHabitBuddyProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyProgress] {
        do {
            let rows: [HabitBuddyProgress] = try await client
                .from("v_habit_buddy_progress_status")
                .select("habit_id,user_id,day_key,completed")
                .eq("habit_id", value: habitId.uuidString.lowercased())
                .gte("day_key", value: fromDayKey)
                .lte("day_key", value: toDayKey)
                .execute()
                .value
            return rows
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchHabitBuddyDayProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyDayProgress] {
        do {
            let rows: [HabitBuddyDayProgress] = try await client
                .from("v_habit_buddy_day_progress")
                .select("habit_id,user_id,day_key,completed,is_skipped")
                .eq("habit_id", value: habitId.uuidString.lowercased())
                .gte("day_key", value: fromDayKey)
                .lte("day_key", value: toDayKey)
                .execute()
                .value
            return rows
        } catch {
            throw error.asDomainError
        }
    }

    @inline(__always)
    private func logSupabaseError(_ error: Error, context: String) {
        #if DEBUG
        print("❌ [RemoteHabitRepository] \(context) error: \(error)")
        #endif
    }

    private func replaceHabitRecurrenceDays(habitId: UUID, dows: [Int16]) async throws {
        let habitIdStr = habitId.uuidString.lowercased()
        do {
            DBCallCounter.increment()
            _ = try await client.from("habit_recurrence_days").delete().eq("habit_id", value: habitIdStr).execute()
            guard !dows.isEmpty else { return }
            struct Day: Encodable { let habit_id: String; let dow: Int16 }
            let rows = dows.map { Day(habit_id: habitIdStr, dow: $0) }
            DBCallCounter.increment()
            try await client.from("habit_recurrence_days").insert(rows).execute()
        } catch {
            throw error.asDomainError
        }
    }
    
    // MARK: - Leaderboard Query
    public func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitWeeklyProgress] {
        guard !userIds.isEmpty else { return [] }
        
        let userIdStrings = userIds.map { $0.uuidString.lowercased() }
        
        // Query completed habit occurrences (joined with progress) for the week window
        struct LeaderboardProgressDTO: Decodable {
            let habit_id: UUID
            let day_key: String
            let user_id: UUID
        }
        
        do {
            let results: [LeaderboardProgressDTO] = try await client
                .from("v_habit_occurrences_progress")
                .select("habit_id, day_key, user_id")
                .in("user_id", values: userIdStrings)
                .eq("completed", value: true)
                .gte("day_key", value: startKey)
                .lte("day_key", value: endKey)
                .execute()
                .value
            
            return results.map { dto in
                HabitWeeklyProgress(userId: dto.user_id, habitId: dto.habit_id, dayKey: dto.day_key)
            }
        } catch {
            throw error.asDomainError
        }
    }
    
    // MARK: - Batch Operations
    
    public func ensureOccurrences(startDate: Date, endDate: Date) async throws -> Int {
        // Format dates as YYYY-MM-DD for the SQL function
        struct EnsureParams: Encodable {
            let p_start_date: String
            let p_end_date: String
        }
        
        let params = EnsureParams(
            p_start_date: AppFormatters.dayKeyUTC.string(from: startDate),
            p_end_date: AppFormatters.dayKeyUTC.string(from: endDate)
        )
        
        do {
            let response = try await client
                .rpc("ensure_habit_occurrences", params: params)
                .execute()
            
            // Parse the integer result
            if let count = try? JSONDecoder().decode(Int.self, from: response.data) {
                return count
            }
            
            return 0
        } catch {
            throw error.asDomainError
        }
    }
}
