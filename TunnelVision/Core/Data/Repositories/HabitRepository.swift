import Supabase
import Foundation

public final class HabitRepository: HabitRepositoryProtocol {
    private let client: SupabaseClient
    private static let iso8601Formatter = ISO8601DateFormatter()
    
    public init(client: SupabaseClient) {
        self.client = client
    }

    

    public func fetchScheduleHabits(userId: UUID) async throws -> [ScheduleHabitRow] {
        let response = try await client
            .from("habits")
            .select("id,title,frequency_type,timezone,habit_schedule(from_time,to_time),habit_recurrence_days(dow)")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("habit_type", value: "schedule")
            .execute()
        
        return try JSONDecoder.tv().decode([ScheduleHabitRow].self, from: response.data)
    }

    public func fetchHabitsHeader(ids: Set<UUID>) async throws -> [HabitHeaderRow] {
        guard !ids.isEmpty else { return [] }
        let response = try await client
            .from("habits")
            .select("id,user_id,title,emoji,vision_group_id")
            .in("id", values: ids.map { $0.uuidString.lowercased() })
            .execute()
        
        return try JSONDecoder.tv().decode([HabitHeaderRow].self, from: response.data)
    }

    public func fetchHabitsByUser(userIds: [UUID]) async throws -> [HabitHeaderRow] {
        guard !userIds.isEmpty else { return [] }
        let response = try await client
            .from("habits")
            .select("id,user_id,title,emoji,vision_group_id")
            .in("user_id", values: userIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([HabitHeaderRow].self, from: response.data)
    }

    public func fetchHabits(userId: UUID) async throws -> [HabitRow] {
        let response = try await client.from("habits")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
            .order("created_at", ascending: false)
            .execute()
        return try JSONDecoder.tv().decode([HabitRow].self, from: response.data)
    }

    public func fetchDBHabits(userId: UUID, limit: Int? = nil) async throws -> [DBHabit] {
        var query = client.from("habits")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
            .order("created_at", ascending: false)
        
        if let limit = limit {
            query = query.limit(limit)
        }
        
        let response = try await query.execute()
        return try JSONDecoder.tv().decode([DBHabit].self, from: response.data)
    }

    public func countHabits(userId: UUID) async throws -> Int {
        let response = try await client
            .from("habits")
            .select("id", head: true, count: .exact)
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
        return response.count ?? 0
    }

    public func countHabitsInVision(userId: UUID, visionGroupId: UUID) async throws -> Int {
        let res = try await client
            .from("habits")
            .select("id", head: true, count: .exact)
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("vision_group_id", value: visionGroupId.uuidString.lowercased())
            .execute()
        return res.count ?? 0
    }

    public func fetchHabitsInVision(userId: UUID, visionGroupId: UUID) async throws -> [DBHabit] {
        let res = try await client
            .from("habits")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("vision_group_id", value: visionGroupId.uuidString.lowercased())
            .execute()
        return try JSONDecoder.tv().decode([DBHabit].self, from: res.data)
    }

    public func migrateHabitsToVision(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int {
        struct UpdateVision: Encodable { let vision_group_id: String }
        let res = try await client
            .from("habits")
            .update(UpdateVision(vision_group_id: toNewVisionId.uuidString.lowercased()))
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("vision_group_id", value: fromOldVisionId.uuidString.lowercased())
            .select("id")
            .execute()
        let affected = try JSONDecoder.tv().decode([[String: String]].self, from: res.data)
        return affected.count
    }

    public func fetchHabitVisionGroups(userId: UUID) async throws -> [HabitVisionGroupRow] {
        let response = try await client
            .from("habits")
            .select("id,vision_group_id")
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
        return try JSONDecoder.tv().decode([HabitVisionGroupRow].self, from: response.data)
    }

    public func fetchHabitVisionGroups(habitIds: [UUID]) async throws -> [HabitVisionGroupRow] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client
            .from("habits")
            .select("id,vision_group_id")
            .in("id", values: habitIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([HabitVisionGroupRow].self, from: response.data)
    }

    public func fetchHabitStatuses(userIds: [UUID], dayKey: String) async throws -> [HabitStatusRow] {
        guard !userIds.isEmpty else { return [] }
        let response = try await client
            .from("v_habits_in_progress")
            .select("habit_id,user_id,day_key,completed,start_at")
            .in("user_id", values: userIds.map { $0.uuidString.lowercased() })
            .eq("day_key", value: dayKey)
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitStatusRow].self, from: response.data)
    }

    public func fetchHabitStatuses(
        userIds: [UUID],
        completed: Bool,
        startDate: String,
        endDate: String
    ) async throws -> [HabitStatusRow] {
        guard !userIds.isEmpty else { return [] }
        let response = try await client
            .from("v_habits_in_progress")
            .select("habit_id,user_id,day_key,completed,start_at")
            .in("user_id", values: userIds.map { $0.uuidString.lowercased() })
            .eq("completed", value: completed)
            .gte("day_key", value: startDate)
            .lte("day_key", value: endDate)
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitStatusRow].self, from: response.data)
    }

    public func fetchHabitsDoneToday(userId: UUID) async throws -> Int {
        let response = try await client
            .rpc("habits_done_today", params: ["user_uuid": userId.uuidString])
            .execute()
            
        if let dict = try JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
           let value = dict.first?["habits_done_today"] as? Int {
            return value
        }
        return 0
    }

    public func fetchHabitBlockConfigs(habitId: UUID, active: Bool) async throws -> [HabitBlockConfigRow] {
        let response = try await client
            .from("habit_blocks")
            .select("habit_id,item_type,identifiers,active")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("active", value: active)
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitBlockConfigRow].self, from: response.data)
    }

    public func deleteHabitBlockConfigs(for habitId: UUID) async throws {
        _ = try await client
            .from("habit_blocks")
            .delete()
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .execute()
    }

    public func insertHabitBlockConfigs(rows: [HabitBlockConfigRow]) async throws {
        guard !rows.isEmpty else { return }
        let inserts: [[String: AnyCodable]] = rows.map { row in
            [
                "habit_id": AnyCodable(row.habit_id.uuidString.lowercased()),
                "item_type": AnyCodable(row.item_type),
                "identifiers": AnyCodable(row.identifiers),
                "active": AnyCodable(row.active ?? true)
            ]
        }
        _ = try await client
            .from("habit_blocks")
            .insert(inserts)
            .execute()
    }

    public func fetchHabitFeedInProgress(
        userId: UUID,
        fromDayKey: String,
        toDayKey: String
    ) async throws -> [HabitFeedInProgressRow] {
        let response = try await client.from("habit_occurrences")
            .select("""
                habit_id,day_key,start_at,end_at,updated_at,
                habits:habits(id,user_id,title,emoji,habit_type,timezone,updated_at),
                habit_progress:habit_progress(value,unit,completed,is_skipped,completed_at,updated_at)
            """)
            .gte("day_key", value: fromDayKey).lte("day_key", value: toDayKey)
            .eq("habits.user_id", value: userId.uuidString.lowercased())
            .order("day_key", ascending: true).order("start_at", ascending: true, nullsFirst: true)
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitFeedInProgressRow].self, from: response.data)
    }

    public func fetchHabitsLite(userId: UUID) async throws -> [HabitHeaderRow] {
        let response = try await client.from("habits")
            .select("id,user_id,title,emoji,habit_type,timezone")
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
            
        return try JSONDecoder.tv().decode([HabitHeaderRow].self, from: response.data)
    }

    public func fetchHabitRecurrenceMeta(userId: UUID) async throws -> [HabitRecurrenceMetaRow] {
        let response = try await client
            .from("habits")
            .select("id,frequency_type,created_at")
            .eq("user_id", value: userId.uuidString)
            .execute()
        
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible // Ensure consistent date decoding
        return try decoder.decode([HabitRecurrenceMetaRow].self, from: response.data)
    }

    public func fetchHabitRecurrenceDays(habitIds: [UUID]) async throws -> [HabitRecurrenceDayRow] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client
            .from("habit_recurrence_days")
            .select("habit_id,dow")
            .in("habit_id", values: habitIds.map { $0.uuidString })
            .execute()
        
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible // Ensure consistent date decoding
        return try decoder.decode([HabitRecurrenceDayRow].self, from: response.data)
    }

    public func fetchHabitRecurrenceDays(habitId: UUID) async throws -> [HabitRecurrenceDayRow] {
        let response = try await client.from("habit_recurrence_days")
            .select("habit_id,dow")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .order("dow", ascending: true)
            .execute()
        let decoder = JSONDecoder.tv()
        return try decoder.decode([HabitRecurrenceDayRow].self, from: response.data)
    }

    public func fetchHabitRecurrenceDays(habitIds: [String]) async throws -> [DBHabitRecurrenceDay] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client.from("habit_recurrence_days").select().in("habit_id", values: habitIds).execute()
        return try JSONDecoder.tv().decode([DBHabitRecurrenceDay].self, from: response.data)
    }

    public func fetchHabitSettings(id: UUID) async throws -> HabitSettingsRow {
        let response = try await client.from("habits")
            .select("id,timezone,habit_type")
            .eq("id", value: id.uuidString.lowercased())
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(HabitSettingsRow.self, from: response.data)
    }

    public func fetchHabitOccurrencesForReconciliation(
        userId: UUID,
        todayKey: String
    ) async throws -> [HabitBlockingReconciliationRow] {
        let response = try await client
            .from("habit_occurrences")
            .select("""
                habit_id,start_at,day_key,
                habits!inner(title,emoji,habit_type,habit_timer(duration_seconds)),
                habit_progress(completed,is_skipped)
            """)
            .eq("habits.user_id", value: userId.uuidString.lowercased())
            .eq("habits.habit_type", value: "timer")
            .eq("day_key", value: todayKey)
            .not("start_at", operator: .is, value: "null")
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitBlockingReconciliationRow].self, from: response.data)
    }

    public func upsertHabitOccurrenceLite(habitId: UUID, dayKey: String) async throws -> UUID {
        struct InsertOcc: Encodable { let habit_id: String; let day_key: String }
        let payload = InsertOcc(habit_id: habitId.uuidString.lowercased(), day_key: dayKey)
        
        let response = try await client.from("habit_occurrences")
            .upsert(payload, onConflict: "habit_id,day_key")
            .select("id")
            .single()
            .execute()
            
        struct Row: Decodable { let id: UUID }
        return try JSONDecoder.tv().decode(Row.self, from: response.data).id
    }

    public func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        let response = try await client.from("habit_occurrences")
            .select("id")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("day_key", value: dayKey)
            .limit(1)
            .execute()
            
        struct Row: Decodable { let id: UUID }
        let rows = try JSONDecoder.tv().decode([Row].self, from: response.data)
        return rows.first?.id
    }

    public func fetchHabitOccurrences(
        habitId: UUID,
        fromDayKey: String,
        toDayKey: String
    ) async throws -> [HabitOccurrenceRow] {
        let response = try await client.from("habit_occurrences")
            .select("id,habit_id,day_key,start_at,end_at")
            .eq("habit_id", value: habitId.uuidString)
            .gte("day_key", value: fromDayKey)
            .lte("day_key", value: toDayKey)
            .order("day_key", ascending: true)
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitOccurrenceRow].self, from: response.data)
    }

    public func upsertHabitOccurrence(
        habitId: UUID,
        dayKey: String,
        startAt: Date?
    ) async throws -> HabitOccurrenceRow {
        struct Insert: Encodable { let habit_id: String; let day_key: String; let start_at: String? }
        let start = startAt.map { Self.iso8601Formatter.string(from: $0) }
        let payload = Insert(habit_id: habitId.uuidString, day_key: dayKey, start_at: start)
        
        _ = try? await client.from("habit_occurrences").insert(payload).execute()
        
        let response = try await client.from("habit_occurrences")
            .select()
            .eq("habit_id", value: habitId.uuidString)
            .eq("day_key", value: dayKey)
            .single()
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode(HabitOccurrenceRow.self, from: response.data)
    }

    public func deleteHabitOccurrence(id: UUID) async throws {
        _ = try await client.from("habit_occurrences")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
    }

    public func startHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date) async throws {
        struct StartOccParams: Encodable {
            let habit_id: String
            let day_key: String
            let start_at: String
        }
        let params = StartOccParams(
            habit_id: habitId.uuidString.lowercased(),
            day_key: dayKey,
            start_at: HabitDateFormatter.iso8601.string(from: startAt)
        )
        _ = try await client.rpc("start_habit_occurrence", params: params).execute()
    }

    public func updateHabitOccurrenceTimes(
        id: UUID,
        startAt: Date?,
        endAt: Date?
    ) async throws -> HabitOccurrenceRow {
        struct Update: Encodable { let start_at: String?; let end_at: String? }
        let payload = Update(
            start_at: startAt.map { Self.iso8601Formatter.string(from: $0) },
            end_at: endAt.map { Self.iso8601Formatter.string(from: $0) }
        )
        
        let response = try await client
            .from("habit_occurrences")
            .update(payload)
            .eq("id", value: id.uuidString)
            .select()
            .single()
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode(HabitOccurrenceRow.self, from: response.data)
    }

    public func updateHabitOccurrenceEndAt(id: UUID, endAt: String) async throws {
        _ = try await client.from("habit_occurrences")
            .update(["end_at": endAt])
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }

    public func ensureOccurrence(habitId: UUID, dayKey: String) async throws -> UUID {
        let normalizedKey = DayKeyUtils.sanitize(dayKey)
        if let id = try await fetchOccurrenceId(habitId: habitId, dayKey: normalizedKey) { return id }
        struct InsertOcc: Encodable { let habit_id: String; let day_key: String }
        let payload = InsertOcc(habit_id: habitId.uuidString, day_key: normalizedKey)
        do {
            let res = try await client.from("habit_occurrences")
                .upsert(payload, onConflict: "habit_id,day_key").select("id").single().execute()
            struct Row: Decodable { let id: UUID }
            return try JSONDecoder.tv().decode(Row.self, from: res.data).id
        } catch {
            if let id = try await fetchOccurrenceId(habitId: habitId, dayKey: normalizedKey) { return id }
            throw error
        }
    }

    public func upsertHabitProgress(
        habitId: UUID,
        dayKey: String,
        value: Double,
        unit: String,
        completed: Bool
    ) async throws {
        struct Params: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_value: Double
            let p_unit: String
            let p_completed: Bool
        }
        
        let params = Params(
            p_habit_id: habitId.uuidString.lowercased(),
            p_day_key: dayKey,
            p_value: value,
            p_unit: unit,
            p_completed: completed
        )
        
        _ = try await client.rpc("upsert_habit_progress", params: params).execute()
    }

    public func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitProgressRow] {
        let response = try await client
            .from("v_habits_in_progress")
            .select("user_id, completed")
            .in("user_id", values: userIds.map { $0.uuidString.lowercased() })
            .eq("completed", value: true)
            .gte("day_key", value: startKey)
            .lte("day_key", value: endKey)
            .execute()
            
        return try JSONDecoder.tv().decode([HabitProgressRow].self, from: response.data)
    }

    public func fetchHabitProgressList(occurrenceId: UUID) async throws -> [DBHabitProgress] {
        let response = try await client
            .from("habit_progress")
            .select("id,occurrence_id,value,unit,completed,completed_at")
            .eq("occurrence_id", value: occurrenceId.uuidString.lowercased())
            .execute()
            
        return try JSONDecoder.tv().decode([DBHabitProgress].self, from: response.data)
    }

    public func updateHabitProgress(id: UUID, payload: HabitProgressUpdatePayload) async throws {
        _ = try await client.from("habit_progress")
            .update(payload) // Payload is already Encodable
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }

    public func updateHabitProgress(id: UUID, payload: UpdateProg) async throws {
        _ = try await client.from("habit_progress").update(payload).eq("id", value: id.uuidString).execute()
    }

    public func updateHabitProgress(id: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> DBHabitProgress {
        let payload: [String: AnyCodable] = [
            "value": AnyCodable(value),
            "unit": AnyCodable(unit),
            "completed": AnyCodable(completed),
            "completed_at": AnyCodable(completedAt as Any)
        ]
        
        let response = try await client
            .from("habit_progress")
            .update(payload)
            .eq("id", value: id.uuidString.lowercased())
            .select()
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(DBHabitProgress.self, from: response.data)
    }

    public func insertHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> DBHabitProgress {
        let payload: [String: AnyCodable] = [
            "occurrence_id": AnyCodable(occurrenceId.uuidString.lowercased()),
            "value": AnyCodable(value),
            "unit": AnyCodable(unit),
            "completed": AnyCodable(completed),
            "completed_at": AnyCodable(completedAt as Any)
        ]
        
        let response = try await client
            .from("habit_progress")
            .insert(payload)
            .select()
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(DBHabitProgress.self, from: response.data)
    }

    public func insertHabitProgress(
        occurrenceId: UUID,
        value: Double,
        unit: String,
        completed: Bool,
        isSkipped: Bool,
        completedAt: String?
    ) async throws {
        struct Insert: Encodable {
            let occurrence_id: String
            let value: Double
            let unit: String
            let completed: Bool
            let is_skipped: Bool
            let completed_at: String?
        }
        let payload = Insert(
            occurrence_id: occurrenceId.uuidString.lowercased(),
            value: value,
            unit: unit,
            completed: completed,
            is_skipped: isSkipped,
            completed_at: completedAt
        )
        _ = try await client.from("habit_progress").insert(payload).execute()
    }

    public func deleteHabitProgress(occurrenceId: UUID) async throws {
        _ = try await client
            .from("habit_progress")
            .delete()
            .eq("occurrence_id", value: occurrenceId.uuidString.lowercased())
            .execute()
    }

    public func fetchHabitProgressId(occurrenceId: UUID) async throws -> UUID? {
        let response = try await client
            .from("habit_progress")
            .select("id")
            .eq("occurrence_id", value: occurrenceId.uuidString.lowercased())
            .limit(1)
            .execute()
        
        struct IdRow: Decodable { let id: UUID }
        let rows = try JSONDecoder.tv().decode([IdRow].self, from: response.data)
        return rows.first?.id
    }

    public func upsertHabitProgressParams(params: UpsertProgParams) async throws {
        _ = try await client.rpc("upsert_habit_progress", params: params).execute()
    }

    public func fetchHabitTrackGoal(habitId: UUID) async throws -> HabitTrackGoalRow? {
        let response = try await client.from("habit_track_goal")
            .select("habit_id,goal_value")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .limit(1)
            .execute()
            
        let decoder = JSONDecoder.tv()
        let rows = try decoder.decode([HabitTrackGoalRow].self, from: response.data)
        return rows.first
    }

    public func fetchHabitSchedule(habitId: UUID) async throws -> HabitScheduleRow? {
        let response = try await client.from("habit_schedule")
            .select("habit_id,from_time,to_time")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .limit(1)
            .execute()
            
        let decoder = JSONDecoder.tv()
        let rows = try decoder.decode([HabitScheduleRow].self, from: response.data)
        return rows.first
    }

    public func fetchHabitReminder(habitId: UUID) async throws -> HabitReminderRow? {
        let response = try await client.from("habit_reminders")
            .select("habit_id,at_time,enabled")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .limit(1)
            .execute()
        let rows = try JSONDecoder.tv().decode([HabitReminderRow].self, from: response.data)
        return rows.first
    }

    public func fetchAllCompletedHabits(userId: UUID) async throws -> [HabitCompletionRow] {
        let response = try await client
            .from("v_habits_in_progress")
            .select("day_key")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("completed", value: true)
            .execute()
            
        return try JSONDecoder.tv().decode([HabitCompletionRow].self, from: response.data)
    }

    public func fetchPublicHabits(userId: UUID) async throws -> [PublicHabitRow] {
        let response = try await client
            .from("habits")
            .select("id,user_id,title,emoji,habit_type,frequency_type,vision_group_id,visibility")
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
            
        return try JSONDecoder.tv().decode([PublicHabitRow].self, from: response.data)
    }

    public func fetchHabitSchedules(habitIds: [String]) async throws -> [DBHabitSchedule] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client.from("habit_schedule").select().in("habit_id", values: habitIds).execute()
        return try JSONDecoder.tv().decode([DBHabitSchedule].self, from: response.data)
    }

    public func fetchHabitSchedules(habitIds: [UUID]) async throws -> [HabitScheduleRow] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client
            .from("habit_schedule")
            .select("habit_id,from_time,to_time")
            .in("habit_id", values: habitIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([HabitScheduleRow].self, from: response.data)
    }

    public func fetchHabitTimers(habitIds: [String]) async throws -> [DBHabitTimer] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client.from("habit_timer").select().in("habit_id", values: habitIds).execute()
        return try JSONDecoder.tv().decode([DBHabitTimer].self, from: response.data)
    }

    public func fetchHabitTimers(habitIds: [UUID]) async throws -> [HabitTimerRow] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client
            .from("habit_timer")
            .select("habit_id, duration_seconds")
            .in("habit_id", values: habitIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([HabitTimerRow].self, from: response.data)
    }

    public func fetchHabitTimer(habitId: UUID) async throws -> HabitTimerRow? {
        let response = try await client.from("habit_timer")
            .select("habit_id,duration_seconds")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .execute()
        let rows = try JSONDecoder.tv().decode([HabitTimerRow].self, from: response.data)
        return rows.first
    }

    public func fetchHabitTrackGoals(habitIds: [String]) async throws -> [DBHabitTrackGoal] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client.from("habit_track_goal").select().in("habit_id", values: habitIds).execute()
        return try JSONDecoder.tv().decode([DBHabitTrackGoal].self, from: response.data)
    }

    public func fetchHabitTrackGoals(habitIds: [UUID]) async throws -> [HabitTrackGoalRow] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client
            .from("habit_track_goal")
            .select("habit_id,goal_value")
            .in("habit_id", values: habitIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([HabitTrackGoalRow].self, from: response.data)
    }

    public func fetchHabitRecurrences(habitIds: [String]) async throws -> [DBHabitRecurrence] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client.from("habit_recurrences").select().in("habit_id", values: habitIds).execute()
        return try JSONDecoder.tv().decode([DBHabitRecurrence].self, from: response.data)
    }

    public func fetchHabit(id: UUID) async throws -> HabitRow? {
        let response = try await client.from("habits")
            .select("id,user_id,title,emoji,habit_type,timezone,vision_group_id")
            .eq("id", value: id.uuidString.lowercased())
            .execute()
        let rows = try JSONDecoder.tv().decode([HabitRow].self, from: response.data)
        return rows.first
    }

    public func fetchDBHabit(id: UUID) async throws -> DBHabit? {
        let response = try await client.from("habits")
            .select()
            .eq("id", value: id.uuidString.lowercased())
            .execute()
        let rows = try JSONDecoder.tv().decode([DBHabit].self, from: response.data)
        return rows.first
    }

    public func insertHabit(payload: [String: AnyCodable]) async throws -> DBHabit {
        let response = try await client
            .from("habits")
            .insert(payload)
            .select()
            .single()
            .execute()
        return try JSONDecoder.tv().decode(DBHabit.self, from: response.data)
    }

    public func updateHabit(id: UUID, payload: [String: AnyCodable]) async throws -> DBHabit {
        let response = try await client
            .from("habits")
            .update(payload)
            .eq("id", value: id.uuidString.lowercased())
            .select()
            .single()
            .execute()
        return try JSONDecoder.tv().decode(DBHabit.self, from: response.data)
    }

    public func deleteHabit(id: UUID) async throws {
        let habitIdStr = id.uuidString.lowercased()
        // Delete child tables in order (most dependent first)
        _ = try? await client.from("habit_occurrences").delete().eq("habit_id", value: habitIdStr).execute()
        _ = try? await client.from("habit_recurrence_days").delete().eq("habit_id", value: habitIdStr).execute()
        _ = try? await client.from("habit_recurrences").delete().eq("habit_id", value: habitIdStr).execute()
        _ = try? await client.from("habit_schedule").delete().eq("habit_id", value: habitIdStr).execute()
        _ = try? await client.from("habit_timer").delete().eq("habit_id", value: habitIdStr).execute()
        _ = try? await client.from("habit_track_goal").delete().eq("habit_id", value: habitIdStr).execute()
        _ = try? await client.from("habit_reminders").delete().eq("habit_id", value: habitIdStr).execute()
        
        try await client.from("habits").delete().eq("id", value: habitIdStr).execute()
    }

    public func upsertHabitSchedule(habitId: UUID, fromTime: String, toTime: String) async throws {
        struct Payload: Encodable { let habit_id: String; let from_time: String; let to_time: String }
        try await client.from("habit_schedule")
            .upsert(Payload(habit_id: habitId.uuidString.lowercased(), from_time: fromTime, to_time: toTime), onConflict: "habit_id")
            .execute()
    }

    public func upsertHabitTimer(habitId: UUID, seconds: Int) async throws {
        struct Payload: Encodable { let habit_id: String; let duration_seconds: Int }
        try await client.from("habit_timer")
            .upsert(Payload(habit_id: habitId.uuidString.lowercased(), duration_seconds: seconds), onConflict: "habit_id")
            .execute()
    }

    public func upsertHabitTrackGoal(habitId: UUID, goalValue: Int, goalUnit: String) async throws {
        struct Payload: Encodable { let habit_id: String; let goal_value: Int; let goal_unit: String }
        try await client.from("habit_track_goal")
            .upsert(Payload(habit_id: habitId.uuidString.lowercased(), goal_value: goalValue, goal_unit: goalUnit), onConflict: "habit_id")
            .execute()
    }

    public func upsertHabitRecurrence(habitId: UUID, frequency: String) async throws {
        struct Payload: Encodable { let habit_id: String; let frequency: String }
        try await client.from("habit_recurrences")
            .upsert(Payload(habit_id: habitId.uuidString.lowercased(), frequency: frequency), onConflict: "habit_id")
            .execute()
    }

    public func replaceHabitRecurrenceDays(habitId: UUID, dows: [Int16]) async throws {
        let habitIdStr = habitId.uuidString.lowercased()
        _ = try await client.from("habit_recurrence_days").delete().eq("habit_id", value: habitIdStr).execute()
        guard !dows.isEmpty else { return }
        struct Day: Encodable { let habit_id: String; let dow: Int16 }
        let rows = dows.map { Day(habit_id: habitIdStr, dow: $0) }
        try await client.from("habit_recurrence_days").insert(rows).execute()
    }

    public func upsertHabitReminder(habitId: UUID, atTime: String, enabled: Bool) async throws {
        let habitIdStr = habitId.uuidString.lowercased()
        // Delete existing reminder first (habit_reminders has no unique constraint on habit_id)
        try await client.from("habit_reminders")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()
        // Insert new reminder
        struct Payload: Encodable { let habit_id: String; let at_time: String; let enabled: Bool }
        try await client.from("habit_reminders")
            .insert(Payload(habit_id: habitIdStr, at_time: atTime, enabled: enabled))
            .execute()
    }

    public func deleteHabitReminder(habitId: UUID) async throws {
        try await client.from("habit_reminders")
            .delete()
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .execute()
    }

    public func deleteAuxiliaryRows(habitId: UUID, type: String) async throws {
        let table: String
        switch type {
        case "timer": table = "habit_timer"
        case "schedule": table = "habit_schedule"
        case "track": table = "habit_track_goal"
        default: return
        }
        try await client.from(table).delete().eq("habit_id", value: habitId.uuidString.lowercased()).execute()
    }

    public func fetchHabitRecurrence(habitId: UUID) async throws -> HabitRecurrenceRow? {
        let response = try await client.from("habit_recurrences")
            .select("habit_id,frequency")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .execute()
        let rows = try JSONDecoder.tv().decode([HabitRecurrenceRow].self, from: response.data)
        return rows.first
    }

    public func countHabitCompletions(habitId: UUID) async throws -> Int {
        let res = try await client
            .from("v_habits_in_progress")
            .select("day_key", head: false, count: .exact)
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("completed", value: true)
            .execute()
        return res.count ?? 0
    }

    public func fetchHabitsAsFallback(userId: UUID) async throws -> [HabitRow] {
        let res = try await client.from("habits").select("id,user_id,title,emoji,habit_type,timezone").eq("user_id", value: userId.uuidString).execute()
        return try JSONDecoder.tv().decode([HabitRow].self, from: res.data)
    }

    public func queryInProgressRows(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [OccurrenceRow] {
        print("🔍 [HabitRepo] queryInProgressRows CALLED for user=\(userId) from=\(fromDayKey) to=\(toDayKey)")
        
        // First, get this user's habit IDs
        let habitsRes = try await client.from("habits")
            .select("id")
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
        
        struct HabitIdRow: Decodable { let id: UUID }
        let habitIds = try JSONDecoder.tv().decode([HabitIdRow].self, from: habitsRes.data).map(\.id)
        
        guard !habitIds.isEmpty else {
            return []
        }
        
        // Then query occurrences for those habit IDs only
        let habitIdStrings = habitIds.map { $0.uuidString.lowercased() }
        let res = try await client.from("habit_occurrences")
            .select("""
                habit_id,day_key,start_at,end_at,updated_at,
                habits(id,user_id,title,emoji,habit_type,timezone,updated_at),
                habit_progress(value,unit,completed,is_skipped,completed_at,updated_at)
            """)
            .gte("day_key", value: fromDayKey)
            .lte("day_key", value: toDayKey)
            .in("habit_id", values: habitIdStrings)
            .order("day_key", ascending: true)
            .order("start_at", ascending: true, nullsFirst: true)
            .execute()
        
        #if DEBUG
        if let jsonString = String(data: res.data, encoding: .utf8) {
            print("🔍 [HabitRepo] queryInProgressRows raw JSON (first 2000 chars): \(String(jsonString.prefix(2000)))")
        }
        #endif
        
        let dec = JSONDecoder.tv(); dec.dateDecodingStrategy = .tv_iso8601Compatible
        return try dec.decode([OccurrenceRow].self, from: res.data)
    }

    public func fetchCompletedDayKeys(userId: UUID, upToDayKey: String) async throws -> [String] {
        let response = try await client
            .from("v_habits_in_progress")
            .select("day_key")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("completed", value: true)
            .lte("day_key", value: upToDayKey)
            .execute()
            
        struct DayKeyRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([DayKeyRow].self, from: response.data)
        return rows.map { $0.day_key }
    }

    public func fetchCompletedDayKeysByHabit(habitId: UUID) async throws -> [String] {
        let response = try await client
            .from("v_habits_in_progress")
            .select("day_key")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("completed", value: true)
            .execute()
            
        struct DayKeyRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([DayKeyRow].self, from: response.data)
        return rows.map { $0.day_key }
    }

    public func fetchHabitsPartial(targetUserId: UUID) async throws -> [HabitPartialRow] {
        let response = try await client
            .from("habits")
            .select("id,vision_group_id")
            .eq("user_id", value: targetUserId.uuidString)
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitPartialRow].self, from: response.data)
    }

    public func fetchHabitOccurrenceEtag(habitId: UUID, dayKey: String) async throws -> Date? {
        struct ProgressNested: Decodable { let updated_at: Date? }
        struct EtagRow: Decodable {
            let updated_at: Date?
            let habit_progress: [ProgressNested]?
        }
        let res = try await client
            .from("habit_occurrences")
            .select("""
                updated_at,
                habit_progress:habit_progress (
                    updated_at
                )
            """)
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("day_key", value: dayKey)
            .limit(1)
            .execute()
        let dec = JSONDecoder.tv()
        dec.dateDecodingStrategy = .tv_iso8601Compatible
        let rows = try dec.decode([EtagRow].self, from: res.data)
        guard let row = rows.first else { return nil }
        let progressEtag = row.habit_progress?.compactMap { $0.updated_at }.max()
        return [row.updated_at, progressEtag].compactMap { $0 }.max()
    }

    public func fetchActiveTimerOccurrences(userId: UUID) async throws -> [TimerOccurrenceRow] {
        let res = try await client
            .from("habit_occurrences")
            .select("""
                id,
                habit_id,
                day_key,
                start_at,
                habits!inner(title,habit_type,habit_timer(duration_seconds)),
                habit_progress(completed,is_skipped)
            """)
            .eq("habits.user_id", value: userId.uuidString.lowercased())
            .eq("habits.habit_type", value: "timer")
            .not("start_at", operator: .is, value: "null")
            .execute()
        
        return try JSONDecoder.tv().decode([TimerOccurrenceRow].self, from: res.data)
    }

    public func hasIncompleteHabits(visionId: UUID, targetUserId: UUID) async throws -> Bool {
        struct IncompleteParams: Encodable { let vision_uuid: String; let user_uuid: String }
        let res = try await client
            .rpc("vision_has_incomplete_today", params: IncompleteParams(vision_uuid: visionId.uuidString, user_uuid: targetUserId.uuidString))
            .execute()
        
        if let obj = try? JSONSerialization.jsonObject(with: res.data) as? [[String: Any]],
           let first = obj.first,
           let val = first.values.first as? Bool {
            return val
        }
        return true
    }

    public func fetchHabitBlockingReconciliationRows(
        userId: UUID,
        todayKey: String
    ) async throws -> [HabitBlockingReconciliationRow] {
        let response = try await client
            .from("habit_occurrences")
            .select("""
                habit_id,start_at,day_key,
                habits!inner(title,emoji,habit_type,habit_timer(duration_seconds)),
                habit_progress(completed,is_skipped)
            """)
            .eq("habits.user_id", value: userId.uuidString.lowercased())
            .eq("habits.habit_type", value: "timer")
            .eq("day_key", value: todayKey)
            .not("start_at", operator: .is, value: "null")
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitBlockingReconciliationRow].self, from: response.data)
    }

    public func fetchHabitHeader(id: UUID) async throws -> HabitHeaderRow? {
        let response = try await client.from("habits")
            .select("id,user_id,title,emoji,vision_group_id")
            .eq("id", value: id.uuidString.lowercased())
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(HabitHeaderRow.self, from: response.data)
    }

    public func fetchHabitRecurrenceFrequency(habitId: UUID) async throws -> String? {
        let response = try await client.from("habit_recurrences")
            .select("frequency")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .limit(1)
            .execute()
            
        struct FreqRow: Decodable { let frequency: String? }
        let rows = try JSONDecoder.tv().decode([FreqRow].self, from: response.data)
        return rows.first?.frequency
    }

    public func fetchHabitCompletionsCount(habitId: UUID) async throws -> Int {
        let response = try await client
            .from("v_habits_in_progress")
            .select("day_key", head: false, count: .exact)
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("completed", value: true)
            .execute()
        
        return response.count ?? 0
    }

    public func fetchHabitForMomentum(id: UUID) async throws -> DBHabit? {
        let response = try await client.from("habits")
            .select("id,user_id,created_at,frequency_type")
            .eq("id", value: id.uuidString.lowercased())
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(DBHabit.self, from: response.data)
    }

    public func fetchSkippedDayKeys(habitId: UUID) async throws -> [String] {
        let response = try await client.from("v_habits_in_progress")
            .select("day_key")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("is_skipped", value: true)
            .execute()
            
        struct DayKeyRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([DayKeyRow].self, from: response.data)
        return rows.map { $0.day_key }
    }

    public func clearHabitOccurrence(id: UUID) async throws {
        _ = try await client.from("habit_occurrences")
            .update(["start_at": AnyJSON.null, "end_at": AnyJSON.null])
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }

    public func updateHabitProgressExtended(id: UUID, value: Double?, unit: String?, completed: Bool?, isSkipped: Bool?, completedAt: String?) async throws {
        var payload: [String: AnyCodable] = [:]
        if let value = value { payload["value"] = AnyCodable(value) }
        if let unit = unit { payload["unit"] = AnyCodable(unit) }
        if let completed = completed { payload["completed"] = AnyCodable(completed) }
        if let isSkipped = isSkipped { payload["is_skipped"] = AnyCodable(isSkipped) }
        payload["completed_at"] = AnyCodable(completedAt as Any)
        
        _ = try await client.from("habit_progress")
            .update(payload)
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }

    public func insertHabitProgressExtended(occurrenceId: UUID, value: Double, unit: String, completed: Bool, isSkipped: Bool, completedAt: String?) async throws {
        let payload: [String: AnyCodable] = [
            "occurrence_id": AnyCodable(occurrenceId.uuidString.lowercased()),
            "value": AnyCodable(value),
            "unit": AnyCodable(unit),
            "completed": AnyCodable(completed),
            "is_skipped": AnyCodable(isSkipped),
            "completed_at": AnyCodable(completedAt as Any)
        ]
        _ = try await client.from("habit_progress").insert(payload).execute()
    }

    public func fetchOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        let res = try await client.from("habit_occurrences").select("id")
            .eq("habit_id", value: habitId.uuidString).eq("day_key", value: dayKey).limit(1).execute()
        struct Row: Decodable { let id: UUID }
        return try? JSONDecoder.tv().decode([Row].self, from: res.data).first?.id
    }

    public func updateSkipHabitProgress(id: UUID, payload: UpdateSkipProg) async throws {
        _ = try await client.from("habit_progress")
            .update(payload)
            .eq("id", value: id.uuidString)
            .execute()
    }

    public func insertSkipHabitProgress(payload: InsertSkipProg) async throws {
        _ = try await client.from("habit_progress").insert(payload).execute()
    }

    public func clearSkippedFlag(id: UUID) async throws {
        _ = try await client.from("habit_progress")
            .update(ClearSkipped(is_skipped: false))
            .eq("id", value: id.uuidString)
            .execute()
    }

    public func updateHabitOccurrence(id: UUID, payload: UpdateOcc) async throws {
        _ = try await client.from("habit_occurrences")
            .update(payload)
            .eq("id", value: id.uuidString)
            .execute()
    }

    public func updateHabitOccurrence(id: UUID, startAt: String) async throws {
        _ = try await client.from("habit_occurrences")
            .update(["start_at": startAt])
            .eq("id", value: id.uuidString)
            .execute()
    }

    public func resetHabitProgress(id: UUID, payload: ResetProgress) async throws {
        _ = try await client.from("habit_progress")
            .update(payload)
            .eq("id", value: id.uuidString)
            .execute()
    }

    public func insertHabitOccurrence(payload: InsertOcc) async throws {
        _ = try await client.from("habit_occurrences")
            .insert(payload)
            .execute()
    }

    
    public func updateCompleteHabitProgress(id: UUID, payload: UpdateCompleteProg) async throws {
        _ = try await client.from("habit_progress").update(payload).eq("id", value: id.uuidString).execute()
    }

    
    public func insertCompleteHabitProgress(payload: InsertCompleteProg) async throws {
        _ = try await client.from("habit_progress").insert(payload).execute()
    }

    public func updateTrackHabitProgress(id: UUID, payload: UpdateTrackProg) async throws {
        _ = try await client.from("habit_progress").update(payload).eq("id", value: id.uuidString).execute()
    }

    public func insertTrackHabitProgress(payload: InsertTrackProg) async throws {
        _ = try await client.from("habit_progress").insert(payload).execute()
    }

    public func fetchHabitTimezone(id: UUID) async throws -> String? {
        let res = try await client.from("habits").select("timezone").eq("id", value: id.uuidString).single().execute()
        struct Row: Decodable { let timezone: String? }
        let row = try JSONDecoder.tv().decode(Row.self, from: res.data)
        return row.timezone
    }

    public func fetchProgressId(occurrenceId: UUID) async throws -> UUID? {
        let res = try await client.from("habit_progress").select("id").eq("occurrence_id", value: occurrenceId.uuidString).limit(1).execute()
        struct Row: Decodable { let id: UUID }
        return try? JSONDecoder.tv().decode([Row].self, from: res.data).first?.id
    }

    public func fetchTrackGoalValue(habitId: UUID) async throws -> Int? {
        let res = try await client.from("habit_track_goal").select("goal_value").eq("habit_id", value: habitId.uuidString).limit(1).execute()
        struct Row: Decodable { let goal_value: Int }
        return try? JSONDecoder.tv().decode([Row].self, from: res.data).first?.goal_value
    }

    public func fetchHabitType(id: UUID) async throws -> String? {
        let res = try await client.from("habits").select("habit_type").eq("id", value: id.uuidString).single().execute()
        struct Row: Decodable { let habit_type: String? }
        let row = try JSONDecoder.tv().decode(Row.self, from: res.data)
        return row.habit_type
    }
    
    public func updateOccurrenceEndAt(id: UUID, endAt: String) async throws {
        _ = try await client.from("habit_occurrences")
            .update(["end_at": endAt])
            .eq("id", value: id.uuidString)
            .execute()
    }


}
