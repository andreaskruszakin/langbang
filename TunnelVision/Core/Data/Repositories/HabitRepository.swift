import Supabase
import Foundation

public final class HabitRepository: HabitRepositoryProtocol {
    private let client: SupabaseClient
    
    public init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - Standard Habit CRUD

    public func fetchHabit(id: UUID) async throws -> Habit {
        DBCallCounter.increment()
        let habitDTO: PublicSchema.HabitsSelect = try await client
            .from("habits")
            .select()
            .eq("id", value: id.supabaseString)
            .single()
            .execute()
            .value

        DBCallCounter.increment()
        async let scheduleRes: PostgrestResponse<[PublicSchema.HabitScheduleSelect]> = client.from("habit_schedule").select().eq("habit_id", value: id.supabaseString).execute()
        DBCallCounter.increment()
        async let timerRes: PostgrestResponse<[PublicSchema.HabitTimerSelect]> = client.from("habit_timer").select().eq("habit_id", value: id.supabaseString).execute()
        DBCallCounter.increment()
        async let trackGoalRes: PostgrestResponse<[PublicSchema.HabitTrackGoalSelect]> = client.from("habit_track_goal").select().eq("habit_id", value: id.supabaseString).execute()
        DBCallCounter.increment()
        async let recurrenceRes: PostgrestResponse<[PublicSchema.HabitRecurrencesSelect]> = client.from("habit_recurrences").select().eq("habit_id", value: id.supabaseString).execute()
        DBCallCounter.increment()
        async let recurrenceDaysRes: PostgrestResponse<[PublicSchema.HabitRecurrenceDaysSelect]> = client.from("habit_recurrence_days").select().eq("habit_id", value: id.supabaseString).execute()
        DBCallCounter.increment()
        async let remindersRes: PostgrestResponse<[PublicSchema.HabitRemindersSelect]> = client.from("habit_reminders").select().eq("habit_id", value: id.supabaseString).execute()

        let schedule = try await scheduleRes.value
        let timer = try await timerRes.value
        let trackGoal = try await trackGoalRes.value
        let recurrence = try await recurrenceRes.value
        let recurrenceDays = try await recurrenceDaysRes.value
        let reminders = try await remindersRes.value

        return HabitMapper.toDomain(
            habitDTO,
            schedule: schedule.first,
            timer: timer.first,
            trackGoal: trackGoal.first,
            recurrence: recurrence.first,
            recurrenceDays: recurrenceDays,
            reminders: reminders
        )
    }

    public func fetchHabits(ids: [UUID]) async throws -> [Habit] {
        guard !ids.isEmpty else { return [] }
        let habitDTOs: [PublicSchema.HabitsSelect] = try await client
            .from("habits")
            .select()
            .in("id", values: ids.supabaseStrings)
            .execute()
            .value

        guard !habitDTOs.isEmpty else { return [] }
        let habitIds = habitDTOs.map { $0.id.supabaseString }

        async let schedulesRes: PostgrestResponse<[PublicSchema.HabitScheduleSelect]> = client.from("habit_schedule").select().in("habit_id", values: habitIds).execute()
        async let timersRes: PostgrestResponse<[PublicSchema.HabitTimerSelect]> = client.from("habit_timer").select().in("habit_id", values: habitIds).execute()
        async let trackGoalsRes: PostgrestResponse<[PublicSchema.HabitTrackGoalSelect]> = client.from("habit_track_goal").select().in("habit_id", values: habitIds).execute()
        async let recurrencesRes: PostgrestResponse<[PublicSchema.HabitRecurrencesSelect]> = client.from("habit_recurrences").select().in("habit_id", values: habitIds).execute()
        async let recurrenceDaysRes: PostgrestResponse<[PublicSchema.HabitRecurrenceDaysSelect]> = client.from("habit_recurrence_days").select().in("habit_id", values: habitIds).execute()
        async let remindersRes: PostgrestResponse<[PublicSchema.HabitRemindersSelect]> = client.from("habit_reminders").select().in("habit_id", values: habitIds).execute()

        let (schedules, timers, trackGoals, recurrences, recurrenceDays, reminders) = 
            try await (
                schedulesRes.value,
                timersRes.value,
                trackGoalsRes.value,
                recurrencesRes.value,
                recurrenceDaysRes.value,
                remindersRes.value
            )

        let scheduleDict = Dictionary(grouping: schedules, by: { $0.habitId })
        let timerDict = Dictionary(grouping: timers, by: { $0.habitId })
        let trackGoalDict = Dictionary(grouping: trackGoals, by: { $0.habitId })
        let recurrenceDict = Dictionary(grouping: recurrences, by: { $0.habitId })
        let recurrenceDaysDict = Dictionary(grouping: recurrenceDays, by: { $0.habitId })
        let remindersDict = Dictionary(grouping: reminders, by: { $0.habitId })

        return habitDTOs.map { dto in
            HabitMapper.toDomain(
                dto,
                schedule: scheduleDict[dto.id]?.first,
                timer: timerDict[dto.id]?.first,
                trackGoal: trackGoalDict[dto.id]?.first,
                recurrence: recurrenceDict[dto.id]?.first,
                recurrenceDays: recurrenceDaysDict[dto.id] ?? [],
                reminders: remindersDict[dto.id] ?? []
            )
        }
    }

    public func fetchHabits(userId: UUID) async throws -> [Habit] {
        let habitDTOs: [PublicSchema.HabitsSelect] = try await client
            .from("habits")
            .select()
            .eq("user_id", value: userId.supabaseString)
            .execute()
            .value
            
        guard !habitDTOs.isEmpty else { return [] }
        let habitIds = habitDTOs.map { $0.id.supabaseString }
        
        async let schedulesRes: PostgrestResponse<[PublicSchema.HabitScheduleSelect]> = client.from("habit_schedule").select().in("habit_id", values: habitIds).execute()
        async let timersRes: PostgrestResponse<[PublicSchema.HabitTimerSelect]> = client.from("habit_timer").select().in("habit_id", values: habitIds).execute()
        async let trackGoalsRes: PostgrestResponse<[PublicSchema.HabitTrackGoalSelect]> = client.from("habit_track_goal").select().in("habit_id", values: habitIds).execute()
        async let recurrencesRes: PostgrestResponse<[PublicSchema.HabitRecurrencesSelect]> = client.from("habit_recurrences").select().in("habit_id", values: habitIds).execute()
        async let recurrenceDaysRes: PostgrestResponse<[PublicSchema.HabitRecurrenceDaysSelect]> = client.from("habit_recurrence_days").select().in("habit_id", values: habitIds).execute()
        async let remindersRes: PostgrestResponse<[PublicSchema.HabitRemindersSelect]> = client.from("habit_reminders").select().in("habit_id", values: habitIds).execute()

        let (schedules, timers, trackGoals, recurrences, recurrenceDays, reminders) = 
            try await (
                schedulesRes.value,
                timersRes.value,
                trackGoalsRes.value,
                recurrencesRes.value,
                recurrenceDaysRes.value,
                remindersRes.value
            )
        
        let scheduleDict = Dictionary(grouping: schedules, by: { $0.habitId })
        let timerDict = Dictionary(grouping: timers, by: { $0.habitId })
        let trackGoalDict = Dictionary(grouping: trackGoals, by: { $0.habitId })
        let recurrenceDict = Dictionary(grouping: recurrences, by: { $0.habitId })
        let recurrenceDaysDict = Dictionary(grouping: recurrenceDays, by: { $0.habitId })
        let remindersDict = Dictionary(grouping: reminders, by: { $0.habitId })
        
        return habitDTOs.map { dto in
            HabitMapper.toDomain(
                dto,
                schedule: scheduleDict[dto.id]?.first,
                timer: timerDict[dto.id]?.first,
                trackGoal: trackGoalDict[dto.id]?.first,
                recurrence: recurrenceDict[dto.id]?.first,
                recurrenceDays: recurrenceDaysDict[dto.id] ?? [],
                reminders: remindersDict[dto.id] ?? []
            )
        }
    }

    public func createHabit(_ item: Habit) async throws -> Habit {
        let insert = PublicSchema.HabitsInsert(
            createdAt: nil,
            emoji: item.emoji,
            frequencyType: SupabaseEnumMapper.toSupabase(item.recurrence.frequency),
            habitType: PublicSchema.HabitType(rawValue: item.habitType.rawValue),
            id: item.id,
            timezone: item.timezone,
            title: item.title,
            updatedAt: nil,
            userId: item.userId,
            visibility: item.visibility.rawValue,
            visionGroupId: item.visionGroupId
        )
        DBCallCounter.increment()
        _ = try await client.from("habits").insert(insert).execute()
        return try await fetchHabit(id: item.id)
    }

    public func deleteHabit(id: UUID) async throws {
        let habitIdStr = id.supabaseString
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
    }

    // MARK: - Specialized Blocking Query

    public func fetchHabitsWithBlocks(userId: UUID) async throws -> [(habit: Habit, blocks: [HabitBlock])] {
        let habitDTOs: [PublicSchema.HabitsSelect] = try await client
            .from("habits")
            .select()
            .eq("user_id", value: userId.supabaseString)
            .execute()
            .value
            
        guard !habitDTOs.isEmpty else { return [] }
        let habitIds = habitDTOs.map { $0.id.supabaseString }
        
        let schedules: [PublicSchema.HabitScheduleSelect] = try await client.from("habit_schedule").select().in("habit_id", values: habitIds).execute().value
        let timers: [PublicSchema.HabitTimerSelect] = try await client.from("habit_timer").select().in("habit_id", values: habitIds).execute().value
        let trackGoals: [PublicSchema.HabitTrackGoalSelect] = try await client.from("habit_track_goal").select().in("habit_id", values: habitIds).execute().value
        let recurrences: [PublicSchema.HabitRecurrencesSelect] = try await client.from("habit_recurrences").select().in("habit_id", values: habitIds).execute().value
        let recurrenceDays: [PublicSchema.HabitRecurrenceDaysSelect] = try await client.from("habit_recurrence_days").select().in("habit_id", values: habitIds).execute().value
        let reminders: [PublicSchema.HabitRemindersSelect] = try await client.from("habit_reminders").select().in("habit_id", values: habitIds).execute().value
        let blocks: [PublicSchema.HabitBlocksSelect] = try await client.from("habit_blocks").select().in("habit_id", values: habitIds).execute().value
        
        let scheduleDict = Dictionary(grouping: schedules, by: { $0.habitId })
        let timerDict = Dictionary(grouping: timers, by: { $0.habitId })
        let trackGoalDict = Dictionary(grouping: trackGoals, by: { $0.habitId })
        let recurrenceDict = Dictionary(grouping: recurrences, by: { $0.habitId })
        let recurrenceDaysDict = Dictionary(grouping: recurrenceDays, by: { $0.habitId })
        let remindersDict = Dictionary(grouping: reminders, by: { $0.habitId })
        let blocksDict = Dictionary(grouping: blocks, by: { $0.habitId })
        
        return habitDTOs.map { dto in
            let habit = HabitMapper.toDomain(
                dto,
                schedule: scheduleDict[dto.id]?.first,
                timer: timerDict[dto.id]?.first,
                trackGoal: trackGoalDict[dto.id]?.first,
                recurrence: recurrenceDict[dto.id]?.first,
                recurrenceDays: recurrenceDaysDict[dto.id] ?? [],
                reminders: remindersDict[dto.id] ?? []
            )
            let habitBlocks = (blocksDict[dto.id] ?? []).map { HabitBlockMapper.toDomain($0) }
            return (habit: habit, blocks: habitBlocks)
        }
    }

    // MARK: - Standard Habit Occurrence CRUD

    public func fetchHabitOccurrence(id: UUID) async throws -> HabitOccurrence {
        let row: HabitOccurrenceProgressRow = try await client
            .from("v_habit_occurrences_progress")
            .select()
            .eq("id", value: id.supabaseString)
            .single()
            .execute()
            .value
        return mapOccurrence(row)
    }

    public func fetchHabitOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence] {
        let rows: [HabitOccurrenceProgressRow] = try await client
            .from("v_habit_occurrences_progress")
            .select()
            .eq("habit_id", value: habitId.supabaseString)
            .eq("day_key", value: dayKey)
            .execute()
            .value
        return rows.map { mapOccurrence($0) }
    }

    public func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        let rows: [HabitOccurrenceProgressRow] = try await client
            .from("v_habit_occurrences_progress")
            .select()
            .eq("habit_id", value: habitId.supabaseString)
            .gte("day_key", value: fromDayKey)
            .lte("day_key", value: toDayKey)
            .execute()
            .value
        return rows.map { mapOccurrence($0) }
    }

    public func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        let rows: [HabitOccurrenceProgressRow] = try await client
            .from("v_habit_occurrences_progress")
            .select()
            .eq("user_id", value: userId.supabaseString)
            .gte("day_key", value: fromDayKey)
            .lte("day_key", value: toDayKey)
            .execute()
            .value
        return rows.map { mapOccurrence($0) }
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
        let dto: PublicSchema.HabitOccurrencesSelect = try await client.from("habit_occurrences").insert(insert).select().single().execute().value
        return HabitOccurrenceMapper.toDomain(dto)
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
        let dto: PublicSchema.HabitOccurrencesSelect = try await client.from("habit_occurrences").update(update).eq("id", value: item.id.supabaseString).select().single().execute().value
        return HabitOccurrenceMapper.toDomain(dto)
    }

    public func deleteHabitOccurrence(id: UUID) async throws {
        _ = try await client.from("habit_occurrences").delete().eq("id", value: id.supabaseString).execute()
    }

    // MARK: - Standard Habit Progress CRUD

    public func fetchHabitProgress(id: UUID) async throws -> HabitOccurrence.ProgressData {
        let dto: PublicSchema.HabitProgressSelect = try await client
            .from("habit_progress")
            .select()
            .eq("id", value: id.supabaseString)
            .single()
            .execute()
            .value
        
        return HabitOccurrence.ProgressData(
            id: dto.id,
            value: NSDecimalNumber(decimal: dto.value).doubleValue,
            unit: SupabaseEnumMapper.toDomain(dto.unit),
            completed: dto.completed,
            completedAt: dto.completedAt?.iso8601ToDate(),
            isSkipped: dto.isSkipped,
            updatedAt: dto.updatedAt.iso8601ToDate() ?? Date()
        )
    }

    public func fetchHabitProgress(occurrenceId: UUID) async throws -> [HabitOccurrence.ProgressData] {
        let dtos: [PublicSchema.HabitProgressSelect] = try await client
            .from("habit_progress")
            .select()
            .eq("occurrence_id", value: occurrenceId.supabaseString)
            .execute()
            .value
        
        return dtos.map { dto in
            HabitOccurrence.ProgressData(
                id: dto.id,
                value: NSDecimalNumber(decimal: dto.value).doubleValue,
                unit: SupabaseEnumMapper.toDomain(dto.unit),
                completed: dto.completed,
                completedAt: dto.completedAt?.iso8601ToDate(),
                isSkipped: dto.isSkipped,
                updatedAt: dto.updatedAt.iso8601ToDate() ?? Date()
            )
        }
    }

    public func createHabitProgress(_ item: HabitOccurrence.ProgressData, occurrenceId: UUID) async throws -> HabitOccurrence.ProgressData {
        let insert = PublicSchema.HabitProgressInsert(
            completed: item.completed,
            completedAt: item.completedAt.map { AppFormatters.iso8601.string(from: $0) },
            id: item.id,
            isSkipped: item.isSkipped,
            occurrenceId: occurrenceId,
            unit: SupabaseEnumMapper.toSupabase(item.unit),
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
            unit: SupabaseEnumMapper.toSupabase(item.unit),
            updatedAt: nil,
            value: Decimal(item.value)
        )
        let dto: PublicSchema.HabitProgressSelect = try await client.from("habit_progress").update(update).eq("id", value: item.id.supabaseString).select().single().execute().value
        return try await fetchHabitProgress(id: dto.id)
    }

    public func deleteHabitProgress(id: UUID) async throws {
        _ = try await client.from("habit_progress").delete().eq("id", value: id.supabaseString).execute()
    }

    public func deleteHabitProgress(occurrenceId: UUID) async throws {
        _ = try await client.from("habit_progress").delete().eq("occurrence_id", value: occurrenceId.supabaseString).execute()
    }

    // MARK: - Standard Habit Block CRUD

    public func fetchHabitBlocks(habitId: UUID) async throws -> [HabitBlock] {
        let dtos: [PublicSchema.HabitBlocksSelect] = try await client.from("habit_blocks").select().eq("habit_id", value: habitId.supabaseString).execute().value
        return dtos.map { HabitBlockMapper.toDomain($0) }
    }

    public func createHabitBlock(_ item: HabitBlock) async throws -> HabitBlock {
        let insert = PublicSchema.HabitBlocksInsert(active: item.active, createdAt: nil, habitId: item.habitId, id: item.id, identifiers: try AnyJSON(item.identifiers), itemType: item.itemType, updatedAt: nil)
        let dto: PublicSchema.HabitBlocksSelect = try await client.from("habit_blocks").insert(insert).select().single().execute().value
        return HabitBlockMapper.toDomain(dto)
    }

    public func updateHabitBlock(_ item: HabitBlock) async throws -> HabitBlock {
        let update = PublicSchema.HabitBlocksUpdate(active: item.active, createdAt: nil, habitId: nil, id: nil, identifiers: try AnyJSON(item.identifiers), itemType: nil, updatedAt: nil)
        let dto: PublicSchema.HabitBlocksSelect = try await client.from("habit_blocks").update(update).eq("id", value: item.id.supabaseString).select().single().execute().value
        return HabitBlockMapper.toDomain(dto)
    }

    public func deleteHabitBlock(habitId: UUID, itemType: String?) async throws {
        var query = client.from("habit_blocks").delete().eq("habit_id", value: habitId.supabaseString)
        if let itemType = itemType { query = query.eq("item_type", value: itemType) }
        _ = try await query.execute()
    }

    // MARK: - Standard Habit Component CRUD

    public func fetchHabitTrackGoal(habitId: UUID) async throws -> Habit.TrackGoalData? {
        DBCallCounter.increment()
        let dtos: [PublicSchema.HabitTrackGoalSelect] = try await client.from("habit_track_goal").select().eq("habit_id", value: habitId.supabaseString).execute().value
        return dtos.first.map { HabitMapper.toDomain($0) }
    }

    public func createHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData {
        let insert = PublicSchema.HabitTrackGoalInsert(goalUnit: item.goalUnit, goalValue: Int32(item.goalValue), habitId: habitId)
        DBCallCounter.increment()
        let dto: PublicSchema.HabitTrackGoalSelect = try await client.from("habit_track_goal").insert(insert).select().single().execute().value
        return HabitMapper.toDomain(dto)
    }

    public func updateHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData {
        let update = PublicSchema.HabitTrackGoalUpdate(goalUnit: item.goalUnit, goalValue: Int32(item.goalValue), habitId: nil)
        DBCallCounter.increment()
        let dto: PublicSchema.HabitTrackGoalSelect = try await client.from("habit_track_goal").update(update).eq("habit_id", value: habitId.supabaseString).select().single().execute().value
        return HabitMapper.toDomain(dto)
    }

    public func deleteHabitTrackGoal(habitId: UUID) async throws {
        DBCallCounter.increment()
        _ = try await client.from("habit_track_goal").delete().eq("habit_id", value: habitId.supabaseString).execute()
    }

    public func fetchHabitSchedule(habitId: UUID) async throws -> Habit.ScheduleData? {
        DBCallCounter.increment()
        let dtos: [PublicSchema.HabitScheduleSelect] = try await client.from("habit_schedule").select().eq("habit_id", value: habitId.supabaseString).execute().value
        return dtos.first.flatMap { HabitMapper.toDomain($0) }
    }

    public func createHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData {
        let insert = PublicSchema.HabitScheduleInsert(fromTime: item.fromTime.asString, habitId: habitId, toTime: item.toTime.asString)
        DBCallCounter.increment()
        let dto: PublicSchema.HabitScheduleSelect = try await client.from("habit_schedule").insert(insert).select().single().execute().value
        return HabitMapper.toDomain(dto) ?? item
    }

    public func updateHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData {
        let update = PublicSchema.HabitScheduleUpdate(fromTime: item.fromTime.asString, habitId: nil, toTime: item.toTime.asString)
        DBCallCounter.increment()
        let dto: PublicSchema.HabitScheduleSelect = try await client.from("habit_schedule").update(update).eq("habit_id", value: habitId.supabaseString).select().single().execute().value
        return HabitMapper.toDomain(dto) ?? item
    }

    public func deleteHabitSchedule(habitId: UUID) async throws {
        DBCallCounter.increment()
        _ = try await client.from("habit_schedule").delete().eq("habit_id", value: habitId.supabaseString).execute()
    }

    public func fetchHabitTimer(habitId: UUID) async throws -> Habit.TimerData? {
        DBCallCounter.increment()
        let dtos: [PublicSchema.HabitTimerSelect] = try await client.from("habit_timer").select().eq("habit_id", value: habitId.supabaseString).execute().value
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
        let dto: PublicSchema.HabitTimerSelect = try await client.from("habit_timer").update(update).eq("habit_id", value: habitId.supabaseString).select().single().execute().value
        return HabitMapper.toDomain(dto)
    }

    public func deleteHabitTimer(habitId: UUID) async throws {
        DBCallCounter.increment()
        _ = try await client.from("habit_timer").delete().eq("habit_id", value: habitId.supabaseString).execute()
    }

    public func fetchHabitRecurrence(habitId: UUID) async throws -> Habit.RecurrenceData? {
        DBCallCounter.increment()
        let dtos: [PublicSchema.HabitRecurrencesSelect] = try await client.from("habit_recurrences").select().eq("habit_id", value: habitId.supabaseString).execute().value
        guard let dto = dtos.first else { return nil }
        DBCallCounter.increment()
        let days: [PublicSchema.HabitRecurrenceDaysSelect] = try await client.from("habit_recurrence_days").select().eq("habit_id", value: habitId.supabaseString).execute().value
        return HabitMapper.toDomain(dto, days: days)
    }

    public func createHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws -> Habit.RecurrenceData {
        let insert = PublicSchema.HabitRecurrencesInsert(
            frequency: SupabaseEnumMapper.toSupabase(item.frequency),
            habitId: habitId,
            rules: nil,
            updatedAt: nil
        )
        DBCallCounter.increment()
        _ = try await client.from("habit_recurrences").insert(insert).execute()
        try await replaceHabitRecurrenceDays(habitId: habitId, dows: item.days.sorted().map { Int16($0) })
        return try await fetchHabitRecurrence(habitId: habitId) ?? item
    }

    public func updateHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws {
        let update = PublicSchema.HabitRecurrencesUpdate(
            frequency: SupabaseEnumMapper.toSupabase(item.frequency),
            habitId: nil,
            rules: nil,
            updatedAt: nil
        )
        DBCallCounter.increment()
        _ = try await client.from("habit_recurrences").update(update).eq("habit_id", value: habitId.supabaseString).execute()
        try await replaceHabitRecurrenceDays(habitId: habitId, dows: item.days.sorted().map { Int16($0) })
    }

    public func deleteHabitRecurrence(habitId: UUID) async throws {
        DBCallCounter.increment()
        _ = try await client.from("habit_recurrence_days").delete().eq("habit_id", value: habitId.supabaseString).execute()
        DBCallCounter.increment()
        _ = try await client.from("habit_recurrences").delete().eq("habit_id", value: habitId.supabaseString).execute()
    }

    public func fetchHabitReminders(habitId: UUID) async throws -> [Habit.ReminderData] {
        DBCallCounter.increment()
        let dtos: [PublicSchema.HabitRemindersSelect] = try await client.from("habit_reminders").select().eq("habit_id", value: habitId.supabaseString).execute().value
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
        let dto: PublicSchema.HabitRemindersSelect = try await client.from("habit_reminders").update(update).eq("id", value: item.id.supabaseString).select().single().execute().value
        return HabitMapper.toDomain(dto) ?? item
    }

    public func deleteHabitReminder(id: UUID) async throws {
        DBCallCounter.increment()
        _ = try await client.from("habit_reminders").delete().eq("id", value: id.supabaseString).execute()
    }

    public func deleteHabitReminders(habitId: UUID) async throws {
        DBCallCounter.increment()
        _ = try await client.from("habit_reminders").delete().eq("habit_id", value: habitId.supabaseString).execute()
    }

    // MARK: - Standardized Query Methods (Domain Models)

    public func fetchHabitCompletions(userId: UUID, upToDayKey: String?) async throws -> [HabitCompletion] {
        var query = client.from("v_habits_in_progress").select("day_key").eq("user_id", value: userId.supabaseString).eq("completed", value: true)
        if let upToDayKey = upToDayKey {
            query = query.lte("day_key", value: upToDayKey)
        }
        let response = try await query.execute()
        struct DayKeyRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([DayKeyRow].self, from: response.data)
        return rows.map { HabitCompletion(dayKey: $0.day_key) }
    }

    public func fetchHabitCompletions(habitId: UUID) async throws -> [HabitCompletion] {
        let response = try await client.from("v_habits_in_progress").select("day_key").eq("habit_id", value: habitId.supabaseString).eq("completed", value: true).execute()
        struct DayKeyRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([DayKeyRow].self, from: response.data)
        return rows.map { HabitCompletion(dayKey: $0.day_key) }
    }

    public func fetchHabitSkips(habitId: UUID) async throws -> [HabitSkip] {
        let response = try await client.from("v_habits_in_progress").select("day_key").eq("habit_id", value: habitId.supabaseString).eq("is_skipped", value: true).execute()
        struct DayKeyRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([DayKeyRow].self, from: response.data)
        return rows.map { HabitSkip(dayKey: $0.day_key) }
    }

    public func fetchHabitStats(userId: UUID) async throws -> HabitStats {
        let response = try await client.rpc("habits_done_today", params: ["user_uuid": userId.supabaseString]).execute()
        if let dict = try JSONSerialization.jsonObject(with: response.data) as? [[String: Any]], 
           let value = dict.first?["habits_done_today"] as? Int { 
            return HabitStats(habitsDoneToday: value) 
        }
        return HabitStats(habitsDoneToday: 0)
    }

    public func fetchHabitCount(userId: UUID, visionGroupId: UUID) async throws -> Int {
        let res = try await client.from("habits").select("id", head: true, count: .exact).eq("user_id", value: userId.supabaseString).eq("vision_group_id", value: visionGroupId.supabaseString).execute()
        return res.count ?? 0
    }

    // MARK: - Specialized Methods (Pillar Verbs Only)

    public func updateHabits(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int {
        struct UpdateVision: Encodable { let vision_group_id: String }
        let res = try await client.from("habits").update(UpdateVision(vision_group_id: toNewVisionId.supabaseString)).eq("user_id", value: userId.supabaseString).eq("vision_group_id", value: fromOldVisionId.supabaseString).select("id").execute()
        let affected = try JSONDecoder.tv().decode([[String: String]].self, from: res.data)
        return affected.count
    }

    public func updateHabitProgress(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool) async throws {
        struct UpsertProgParams: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_value: Double
            let p_unit: String
            let p_completed: Bool
        }
        let params = UpsertProgParams(p_habit_id: habitId.supabaseString, p_day_key: dayKey, p_value: value, p_unit: unit, p_completed: completed)
        _ = try await client.rpc("upsert_habit_progress", params: params).execute()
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
        let dto: PublicSchema.HabitProgressSelect = try await client.from("habit_progress").update(update).eq("id", value: id.supabaseString).select().single().execute().value
        return try await fetchHabitProgress(id: dto.id)
    }

    public func createHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> HabitOccurrence.ProgressData {
        guard let progressUnit = PublicSchema.ProgressUnit(rawValue: unit) else {
             throw NSError(domain: "HabitRepository", code: 400, userInfo: [NSLocalizedDescriptionKey: "Invalid progress unit: \(unit)"])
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
        let dto: PublicSchema.HabitProgressSelect = try await client.from("habit_progress").insert(insert).select().single().execute().value
        return try await fetchHabitProgress(id: dto.id)
    }

    public func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        let response = try await client.from("habit_occurrences").select("id").eq("habit_id", value: habitId.supabaseString).eq("day_key", value: dayKey).limit(1).execute()
        struct Row: Decodable { let id: UUID }
        let rows = try JSONDecoder.tv().decode([Row].self, from: response.data)
        return rows.first?.id
    }

    public func createHabitOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence {
        let normalizedKey = DayKeyUtils.sanitize(dayKey)
        struct InsertOcc: Encodable { let habit_id: String; let day_key: String }
        let payload = InsertOcc(habit_id: habitId.supabaseString, day_key: normalizedKey)
        let res = try await client.from("habit_occurrences").upsert(payload, onConflict: "habit_id,day_key").select("id").single().execute()
        struct Row: Decodable { let id: UUID }
        let id = try JSONDecoder.tv().decode(Row.self, from: res.data).id
        return try await fetchHabitOccurrence(id: id)
    }

    public func createHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date?) async throws -> HabitOccurrence {
        let normalizedKey = DayKeyUtils.sanitize(dayKey)
        struct InsertOcc: Encodable { let habit_id: String; let day_key: String; let start_at: String? }
        let payload = InsertOcc(habit_id: habitId.supabaseString, day_key: normalizedKey, start_at: startAt.map { AppFormatters.iso8601.string(from: $0) })
        let dto: PublicSchema.HabitOccurrencesSelect = try await client.from("habit_occurrences").upsert(payload, onConflict: "habit_id,day_key").select().single().execute().value
        return HabitOccurrenceMapper.toDomain(dto)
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
        let dto: PublicSchema.HabitOccurrencesSelect = try await client.from("habit_occurrences").update(update).eq("id", value: id.supabaseString).select().single().execute().value
        return HabitOccurrenceMapper.toDomain(dto)
    }

    private func replaceHabitRecurrenceDays(habitId: UUID, dows: [Int16]) async throws {
        let habitIdStr = habitId.supabaseString
        DBCallCounter.increment()
        _ = try await client.from("habit_recurrence_days").delete().eq("habit_id", value: habitIdStr).execute()
        guard !dows.isEmpty else { return }
        struct Day: Encodable { let habit_id: String; let dow: Int16 }
        let rows = dows.map { Day(habit_id: habitIdStr, dow: $0) }
        DBCallCounter.increment()
        try await client.from("habit_recurrence_days").insert(rows).execute()
    }
    
    // MARK: - Shared Methods (used by HabitMutationService)
    
    public func insertHabit(payload: [String: AnyCodable]) async throws -> UUID {
        var payloadWithId = payload
        let createdId = habitId(from: payloadWithId) ?? UUID()
        payloadWithId["id"] = AnyCodable(createdId.uuidString)
        DBCallCounter.increment()
        _ = try await client.from("habits").insert(payloadWithId).execute()
        return createdId
    }
    
    public func updateHabit(id: UUID, payload: [String: AnyCodable]) async throws {
        DBCallCounter.increment()
        _ = try await client.from("habits").update(payload).eq("id", value: id).execute()
    }

    private func habitId(from payload: [String: AnyCodable]) -> UUID? {
        guard let rawValue = payload["id"]?.value else { return nil }
        if let uuid = rawValue as? UUID { return uuid }
        if let stringValue = rawValue as? String { return UUID(uuidString: stringValue) }
        return nil
    }

    // MARK: - View Mapping (Occurrences + Progress)

    private struct HabitOccurrenceProgressRow: Decodable {
        let id: UUID
        let habitId: UUID
        let userId: UUID
        let dayKey: String
        let startAt: String?
        let endAt: String?
        let updatedAt: String
        let progressId: UUID?
        let value: Decimal?
        let unit: PublicSchema.ProgressUnit?
        let completed: Bool?
        let isSkipped: Bool?
        let completedAt: String?
        let progressUpdatedAt: String?

        enum CodingKeys: String, CodingKey {
            case id
            case habitId = "habit_id"
            case userId = "user_id"
            case dayKey = "day_key"
            case startAt = "start_at"
            case endAt = "end_at"
            case updatedAt = "updated_at"
            case progressId = "progress_id"
            case value
            case unit
            case completed
            case isSkipped = "is_skipped"
            case completedAt = "completed_at"
            case progressUpdatedAt = "progress_updated_at"
        }
    }

    private func mapOccurrence(_ row: HabitOccurrenceProgressRow) -> HabitOccurrence {
        let startAt = row.startAt?.iso8601ToDate()
        let endAt = row.endAt?.iso8601ToDate()
        let updatedAt = row.updatedAt.iso8601ToDate() ?? Date()

        let progress: HabitOccurrence.ProgressData?
        if let progressId = row.progressId,
           let value = row.value,
           let unit = row.unit,
           let completed = row.completed,
           let isSkipped = row.isSkipped,
           let progressUpdatedAt = row.progressUpdatedAt?.iso8601ToDate() {
            progress = HabitOccurrence.ProgressData(
                id: progressId,
                value: NSDecimalNumber(decimal: value).doubleValue,
                unit: SupabaseEnumMapper.toDomain(unit),
                completed: completed,
                completedAt: row.completedAt?.iso8601ToDate(),
                isSkipped: isSkipped,
                updatedAt: progressUpdatedAt
            )
        } else {
            progress = nil
        }

        return HabitOccurrence(
            id: row.id,
            habitId: row.habitId,
            dayKey: row.dayKey,
            startAt: startAt,
            endAt: endAt,
            updatedAt: updatedAt,
            progress: progress
        )
    }
    
    // MARK: - Leaderboard Query
    
    public func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitProgressRow] {
        guard !userIds.isEmpty else { return [] }
        
        let userIdStrings = userIds.map(\.supabaseString)
        
        // Query habit_progress joined with habits to get user_id, filtered by day_key range
        struct LeaderboardProgressDTO: Decodable {
            let habit_id: UUID
            let day_key: String
            let habits: HabitUserDTO
            
            struct HabitUserDTO: Decodable {
                let user_id: UUID
            }
        }
        
        let results: [LeaderboardProgressDTO] = try await client
            .from("habit_occurrences")
            .select("habit_id, day_key, habits!inner(user_id)")
            .in("habits.user_id", values: userIdStrings)
            .gte("day_key", value: startKey)
            .lte("day_key", value: endKey)
            .execute()
            .value
        
        return results.map { dto in
            HabitProgressRow(user_id: dto.habits.user_id, habit_id: dto.habit_id, day_key: dto.day_key)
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
        
        let response = try await client
            .rpc("ensure_habit_occurrences", params: params)
            .execute()
        
        // Parse the integer result
        if let count = try? JSONDecoder().decode(Int.self, from: response.data) {
            #if DEBUG
            print("✅ [BatchOccurrences] Created \(count) occurrences")
            #endif
            return count
        }
        
        return 0
    }
}
