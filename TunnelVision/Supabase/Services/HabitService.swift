import Foundation
import Supabase

/// Thin service responsible for creating and updating habit-like records
/// in the existing `public.habits` table. This keeps habit creation
/// logic out of views and allows unit testing in isolation.
final class HabitService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?
    
    /// Simple in-memory cache for habit drafts (keyed by habit ID)
    /// Entries expire after 60 seconds to ensure fresh data
    private static var draftCache: [UUID: (draft: HabitDraft, timestamp: Date)] = [:]
    private static let cacheTTL: TimeInterval = 60 // 1 minute
    
    /// Clears the cached draft for a habit (call after updates)
    static func invalidateCache(for habitId: UUID) {
        draftCache.removeValue(forKey: habitId)
    }
    
    /// Clears all cached drafts
    static func clearCache() {
        draftCache.removeAll()
    }

    init(client: SupabaseClient, getCurrentUserId: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }

    // MARK: List
    func listHabits() async throws -> [HabitRow] {
        guard let userId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let res = try await client.from("habits")
            .select()
            .eq("user_id", value: userId.uuidString)
            .order("created_at", ascending: false)
            .execute()
        let decoder = JSONDecoder.tv()
        return try decoder.decode([HabitRow].self, from: res.data)
    }

    // MARK: Read
    func readHabit(id: UUID) async throws -> HabitRow? {
        let res = try await client.from("habits")
            .select()
            .eq("id", value: id.uuidString)
            .limit(1)
            .single()
            .execute()
        let decoder = JSONDecoder.tv()
        return try decoder.decode(HabitRow?.self, from: res.data)
    }
    
    // MARK: - Load for Edit
    /// Loads all habit data needed for editing, including schedule/timer/track, recurrence, reminder, and vision.
    /// Returns a fully populated HabitDraft ready for the edit view.
    /// Uses caching for instant loading when data is fresh.
    func loadHabitForEdit(id: UUID) async throws -> HabitDraft {
        // Check cache first
        if let cached = Self.draftCache[id],
           Date().timeIntervalSince(cached.timestamp) < Self.cacheTTL {
            #if DEBUG
            print("✅ [HabitService] Using cached draft for habit \(id)")
            #endif
            return cached.draft
        }
        
        // Use lowercase UUID to match PostgreSQL's normalization
        let habitIdStr = id.uuidString.lowercased()
        
        // Fetch all data in parallel for speed
        async let habitResult = client.from("habits")
            .select("id,title,emoji,habit_type,timezone,vision_group_id")
            .eq("id", value: habitIdStr)
            .single()
            .execute()
        
        async let scheduleResult = client.from("habit_schedule")
            .select("from_time,to_time")
            .eq("habit_id", value: habitIdStr)
            .limit(1)
            .execute()
        
        async let timerResult = client.from("habit_timer")
            .select("duration_seconds")
            .eq("habit_id", value: habitIdStr)
            .limit(1)
            .execute()
        
        async let trackResult = client.from("habit_track_goal")
            .select("goal_value,goal_unit")
            .eq("habit_id", value: habitIdStr)
            .limit(1)
            .execute()
        
        async let recurrenceResult = client.from("habit_recurrence_days")
            .select("dow")
            .eq("habit_id", value: habitIdStr)
            .execute()
        
        async let reminderResult = client.from("habit_reminders")
            .select("at_time,enabled")
            .eq("habit_id", value: habitIdStr)
            .limit(1)
            .execute()
        
        // Await all results
        let (habitRes, scheduleRes, timerRes, trackRes, recurrenceRes, reminderRes) = try await (
            habitResult, scheduleResult, timerResult, trackResult, recurrenceResult, reminderResult
        )
        
        // Parse habit base data
        guard let habitDict = try JSONSerialization.jsonObject(with: habitRes.data) as? [String: Any] else {
            throw ServiceError.invalidPayload
        }
        
        let title = habitDict["title"] as? String ?? ""
        let emoji = habitDict["emoji"] as? String
        let habitTypeStr = habitDict["habit_type"] as? String ?? "schedule"
        let timezone = habitDict["timezone"] as? String
        let visionGroupIdStr = habitDict["vision_group_id"] as? String
        
        let habitType: HabitType = {
            switch habitTypeStr {
            case "track": return .track
            case "timer": return .timer
            default: return .schedule
            }
        }()
        
        // Parse schedule data
        var fromTime: DateComponents?
        var toTime: DateComponents?
        if let scheduleArr = try? JSONSerialization.jsonObject(with: scheduleRes.data) as? [[String: Any]],
           let schedule = scheduleArr.first {
            fromTime = parseTimeString(schedule["from_time"] as? String)
            toTime = parseTimeString(schedule["to_time"] as? String)
        }
        
        // Parse timer data
        var durationSeconds: Int?
        if let timerArr = try? JSONSerialization.jsonObject(with: timerRes.data) as? [[String: Any]],
           let timer = timerArr.first {
            durationSeconds = timer["duration_seconds"] as? Int
        }
        
        // Parse track goal data
        var goalEnabled = false
        var goalValue: Int?
        var goalUnit: String?
        if let trackArr = try? JSONSerialization.jsonObject(with: trackRes.data) as? [[String: Any]],
           let track = trackArr.first {
            goalValue = track["goal_value"] as? Int
            goalUnit = track["goal_unit"] as? String
            // Consider goal enabled if value > 1 or unit is not "times"
            goalEnabled = (goalValue ?? 1) > 1 || (goalUnit != nil && goalUnit != "times")
        }
        
        // Parse recurrence days
        var selectedDays: Set<Int> = []
        if let daysArr = try? JSONSerialization.jsonObject(with: recurrenceRes.data) as? [[String: Any]] {
            for dayRow in daysArr {
                if let dow = dayRow["dow"] as? Int {
                    selectedDays.insert(dow)
                } else if let dow = dayRow["dow"] as? Int16 {
                    selectedDays.insert(Int(dow))
                }
            }
        }
        // If no specific days, default to all days (daily)
        if selectedDays.isEmpty {
            selectedDays = Set(1...7)
        }
        
        // Parse reminder data
        // Note: If a reminder row exists, the reminder is ON (we delete the row when turning off)
        var reminderOn = false
        var reminderAt: DateComponents?
        if let reminderArr = try? JSONSerialization.jsonObject(with: reminderRes.data) as? [[String: Any]],
           let reminder = reminderArr.first {
            // If a reminder row exists, consider it ON
            // The `enabled` field might be Bool, Int, or NSNumber depending on the database
            if let enabledBool = reminder["enabled"] as? Bool {
                reminderOn = enabledBool
            } else if let enabledInt = reminder["enabled"] as? Int {
                reminderOn = enabledInt != 0
            } else if let enabledNum = reminder["enabled"] as? NSNumber {
                reminderOn = enabledNum.boolValue
            } else {
                // Row exists but no enabled field - assume it's on
                reminderOn = true
            }
            reminderAt = parseTimeString(reminder["at_time"] as? String)
            
            #if DEBUG
            print("📅 [HabitService] Loaded reminder: enabled=\(reminderOn), at_time=\(reminder["at_time"] ?? "nil"), raw=\(reminder)")
            #endif
        } else {
            #if DEBUG
            // Log the raw data to debug
            if let rawStr = String(data: reminderRes.data, encoding: .utf8) {
                print("📅 [HabitService] No reminder found for habit, raw response: \(rawStr)")
            } else {
                print("📅 [HabitService] No reminder found for habit")
            }
            #endif
        }
        
        // Load vision group info if present
        var visionId: UUID?
        var visionTag: String?
        var visionEmoji: String?
        
        if let vgIdStr = visionGroupIdStr, let vgId = UUID(uuidString: vgIdStr) {
            visionId = vgId
            
            // Fetch vision group details
            do {
                let groupRes = try await client.from("vision_groups")
                    .select("id,name,emoji")
                    .eq("id", value: vgId.uuidString.lowercased())
                    .single()
                    .execute()
                
                if let groupDict = try JSONSerialization.jsonObject(with: groupRes.data) as? [String: Any] {
                    visionTag = groupDict["name"] as? String
                    visionEmoji = groupDict["emoji"] as? String
                }
            } catch {
                #if DEBUG
                print("⚠️ [HabitService] Failed to load vision group: \(error.localizedDescription)")
                #endif
            }
        }
        
        // Create the draft with all loaded data
        let draft = HabitDraft(
            existingHabitId: id,
            name: title,
            emoji: emoji,
            type: habitType,
            selectedDays: selectedDays,
            reminderOn: reminderOn,
            reminderAt: reminderAt,
            timezone: timezone,
            visionId: visionId,
            visionTag: visionTag,
            visionEmoji: visionEmoji,
            fromTime: fromTime,
            toTime: toTime,
            goalEnabled: goalEnabled,
            goalValue: goalValue,
            goalUnit: goalUnit,
            durationSeconds: durationSeconds
        )
        
        // Cache for instant loading on subsequent opens
        Self.draftCache[id] = (draft, Date())
        
        #if DEBUG
        print("✅ [HabitService] Loaded and cached draft for habit \(id)")
        #endif
        
        return draft
    }
    
    /// Parses a time string (HH:mm:ss or HH:mm) into DateComponents with hour and minute.
    private func parseTimeString(_ timeStr: String?) -> DateComponents? {
        guard let timeStr = timeStr else { return nil }
        let parts = timeStr.split(separator: ":")
        guard parts.count >= 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]) else { return nil }
        return DateComponents(hour: hour, minute: minute)
    }

    // MARK: Insert
    func createHabit(from draft: HabitDraft) async throws -> DBHabit {
        guard let userId = getCurrentUserId() else {
            throw ServiceError.notAuthenticated
        }

        // Resolve vision in parallel with nothing (this is the first network call)
        let sanitizedDraft = try await resolvedDraftWithVision(from: draft, userId: userId)

        // Insert the base habit row - this must complete first as other tables depend on habit_id
        var payload = HabitInsertPayload(userId: userId, draft: sanitizedDraft)
        if requiresAuxiliaryRow(for: sanitizedDraft.type) {
            payload.habit_type = nil
        }

        let response = try await client
            .from("habits")
            .insert(payload)
            .select()
            .single()
            .execute()

        let created = try JSONDecoder.tv().decode(DBHabit.self, from: response.data)

        // Run auxiliary operations in parallel for speed
        // These are independent and can execute concurrently
        try await withThrowingTaskGroup(of: Void.self) { group in
            // 1. Auxiliary rows (schedule/timer/track goal + persist type)
            group.addTask {
                try await self.upsertAuxiliaryRows(for: created.id, with: sanitizedDraft, createdType: sanitizedDraft.type)
            }

            // 2. Recurrence (frequency + days)
            group.addTask {
                try await self.upsertRecurrence(for: created.id, selectedDays: sanitizedDraft.selectedDays)
            }

            // 3. Reminder
            group.addTask {
                try await self.upsertReminder(for: created.id, with: sanitizedDraft)
            }

            // Wait for all tasks to complete
            try await group.waitForAll()
        }

        return created
    }

    // MARK: Update
    /// Updates an existing habit row by id with fields from the draft.
    func updateHabit(id: UUID, from draft: HabitDraft) async throws -> DBHabit {
        guard let userId = getCurrentUserId() else { throw ServiceError.notAuthenticated }

        let sanitizedDraft = try await resolvedDraftWithVision(from: draft, userId: userId)
        let newType = sanitizedDraft.type
        
        // Fetch the current habit type to detect type changes
        let oldType = try await fetchCurrentHabitType(id: id)
        let typeIsChanging = oldType != nil && oldType != newType
        
        // If type is changing, we need a specific order to satisfy DB constraints:
        // 1. Clear habit_type to NULL (so habit doesn't require old child row)
        // 2. Delete old auxiliary row
        // 3. Create new auxiliary row
        // 4. Set habit_type to new value (persistHabitType does this)
        if typeIsChanging, let old = oldType {
            // Step 1: Clear habit_type to NULL
            try await clearHabitType(id: id)
            // Step 2: Delete old auxiliary row
            try await deleteAuxiliaryRows(for: id, type: old)
        }
        
        // Update the habit row (without changing habit_type - that's done by persistHabitType later)
        let payload = HabitUpdatePayload(draft: sanitizedDraft, clearHabitType: true)

        let response = try await client
            .from("habits")
            .update(payload)
            .eq("id", value: id.uuidString)
            .select()
            .single()
            .execute()

        let updated = try JSONDecoder.tv().decode(DBHabit.self, from: response.data)

        // Run auxiliary operations in parallel
        // Note: upsertAuxiliaryRows will create the child row THEN call persistHabitType
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                try await self.upsertAuxiliaryRows(for: id, with: sanitizedDraft, createdType: newType)
            }
            group.addTask {
                try await self.upsertRecurrence(for: id, selectedDays: sanitizedDraft.selectedDays)
            }
            group.addTask {
                try await self.upsertReminder(for: id, with: sanitizedDraft)
            }
            try await group.waitForAll()
        }
        
        // Invalidate cache after update
        Self.invalidateCache(for: id)

        return updated
    }
    
    /// Fetches the current habit type from the database
    private func fetchCurrentHabitType(id: UUID) async throws -> HabitType? {
        struct HabitTypeRow: Decodable { let habit_type: String? }
        let response = try await client
            .from("habits")
            .select("habit_type")
            .eq("id", value: id.uuidString)
            .single()
            .execute()
        let row = try JSONDecoder.tv().decode(HabitTypeRow.self, from: response.data)
        guard let rawType = row.habit_type else { return nil }
        return HabitType(rawValue: rawType)
    }
    
    /// Clears the habit_type to NULL (used during type changes)
    private func clearHabitType(id: UUID) async throws {
        struct ClearType: Encodable { let habit_type: String? }
        try await client
            .from("habits")
            .update(ClearType(habit_type: nil))
            .eq("id", value: id.uuidString)
            .execute()
    }
    
    /// Deletes auxiliary rows for a given habit type (used when changing types)
    private func deleteAuxiliaryRows(for habitId: UUID, type: HabitType) async throws {
        let table: String
        switch type {
        case .timer: table = "habit_timer"
        case .schedule: table = "habit_schedule"
        case .track: table = "habit_track_goals"
        }
        try await client
            .from(table)
            .delete()
            .eq("habit_id", value: habitId.uuidString)
            .execute()
    }

    // MARK: DTO (existing insert/update payloads)
    private struct HabitInsertPayload: Encodable {
        let user_id: String
        let title: String?
        let emoji: String?
        let frequency_type: String?
        var habit_type: String?
        let timezone: String?
        let visibility: String? = nil
        let vision_group_id: String?

        init(userId: UUID, draft: HabitDraft) {
            self.user_id = userId.uuidString
            self.title = draft.name
            self.emoji = draft.emoji
            self.frequency_type = Self.frequencyType(from: draft.selectedDays)
            self.habit_type = draft.type.rawValue
            self.timezone = draft.timezone
            self.vision_group_id = draft.visionId?.uuidString
        }

        static func frequencyType(from days: Set<Int>) -> String? {
            if days.isEmpty { return "none" }
            if days.count == 7 { return "daily" }
            let weekdays: Set<Int> = [1,2,3,4,5]
            let weekends: Set<Int> = [6,7]
            if days == weekdays { return "weekdays" }
            if days == weekends { return "weekends" }
            if days.count == 1 { return "weekly" }
            return "custom"
        }

        static func timeString(from comps: DateComponents?) -> String? {
            guard let hour = comps?.hour, let minute = comps?.minute else { return nil }
            let h = String(format: "%02d", hour)
            let m = String(format: "%02d", minute)
            return "\(h):\(m):00"
        }
    }
    
    private struct HabitUpdatePayload: Encodable {
        let title: String?
        let emoji: String?
        let frequency_type: String?
        let habit_type: String?
        let timezone: String?
        let vision_group_id: String?

        init(draft: HabitDraft, clearHabitType: Bool = false) {
            self.title = draft.name
            self.emoji = draft.emoji
            self.frequency_type = HabitInsertPayload.frequencyType(from: draft.selectedDays)
            self.habit_type = clearHabitType ? nil : draft.type.rawValue
            self.timezone = draft.timezone
            self.vision_group_id = draft.visionId?.uuidString
        }
    }

    // MARK: - Helpers
    /// Applies default emoji and ensures the draft is linked to a vision group.
    /// If no `visionId` is provided, this will resolve or create the per-user
    /// default "Better Me" group and attach its id (and label/emoji) to the draft.
    private func resolvedDraftWithVision(from draft: HabitDraft, userId: UUID) async throws -> HabitDraft {
        var result = draft.ensuringDefaultEmoji()

        guard result.visionId == nil else { return result }

        // Resolve or create the per-user default vision group via the shared manager.
        let defaultVision = try await SupabaseManager.shared.visionGroupsService.ensureDefaultVisionGroup()
        result.visionId = defaultVision.id

        if (result.visionTag?.isEmpty ?? true) {
            result.visionTag = defaultVision.name
        }
        if (result.visionEmoji?.isEmpty ?? true) {
            result.visionEmoji = defaultVision.emoji ?? VisionGroupsService.defaultVisionEmoji
        }

        return result
    }

    private func upsertAuxiliaryRows(for habitId: UUID, with draft: HabitDraft, createdType: HabitType) async throws {
        // Run type-specific upsert and type persistence in parallel
        try await withThrowingTaskGroup(of: Void.self) { group in
        switch createdType {
        case .schedule:
                group.addTask { try await self.upsertSchedule(habitId: habitId, draft: draft) }
        case .timer:
            let seconds = draft.durationSeconds ?? 0
                group.addTask { try await self.upsertTimer(habitId: habitId, seconds: seconds) }
        case .track:
                group.addTask { try await self.upsertTrackGoal(habitId: habitId, draft: draft) }
            }

            // Wait for type-specific row to be created first
            try await group.waitForAll()
        }

        // Now persist the habit type (this depends on auxiliary row existing for some DB constraints)
        try await persistHabitType(createdType, habitId: habitId)

        // For track type, verify the goal exists (debug only, non-blocking)
        #if DEBUG
        if createdType == .track {
            Task { try? await self.ensureTrackGoalExists(habitId: habitId) }
        }
        #endif
    }

    private func upsertSchedule(habitId: UUID, draft: HabitDraft) async throws {
        guard let from = HabitInsertPayload.timeString(from: draft.fromTime),
              let to = HabitInsertPayload.timeString(from: draft.toTime) else {
            throw ServiceError.invalidPayload
        }
        struct Payload: Encodable { let habit_id: String; let from_time: String; let to_time: String }
        try await client.from("habit_schedule")
            .upsert(Payload(habit_id: habitId.uuidString, from_time: from, to_time: to), onConflict: "habit_id")
            .execute()
    }

    private func upsertTimer(habitId: UUID, seconds: Int) async throws {
        struct Payload: Encodable { let habit_id: String; let duration_seconds: Int }
        _ = try await client.from("habit_timer")
            .upsert(Payload(habit_id: habitId.uuidString, duration_seconds: seconds), onConflict: "habit_id")
            .execute()
    }

    private func upsertTrackGoal(habitId: UUID, draft: HabitDraft) async throws {
        let defaultUnit = HabitUnit.times.rawValue

        // When goal is disabled, use sensible defaults (1 time)
        // When goal is enabled, use the user's values
        let goalValue: Int
        let unit: String

        if draft.goalEnabled {
            goalValue = max(1, draft.goalValue ?? 1)
            unit = (draft.goalUnit?.isEmpty ?? true) ? defaultUnit : (draft.goalUnit ?? defaultUnit)
        } else {
            // Goal disabled - use default of 1 time
            goalValue = 1
            unit = defaultUnit
        }

        struct Payload: Encodable { let habit_id: String; let goal_value: Int; let goal_unit: String }
        try await client.from("habit_track_goal")
            .upsert(Payload(habit_id: habitId.uuidString, goal_value: goalValue, goal_unit: unit), onConflict: "habit_id")
            .execute()
    }

    private func persistHabitType(_ type: HabitType, habitId: UUID) async throws {
        struct UpdateType: Encodable { let habit_type: String }
        try await client.from("habits")
            .update(UpdateType(habit_type: type.rawValue))
            .eq("id", value: habitId.uuidString)
            .execute()
#if DEBUG
        let verify = try await client.from("habits")
            .select("habit_type")
            .eq("id", value: habitId.uuidString)
            .single()
            .execute()
        if let dict = try? JSONSerialization.jsonObject(with: verify.data) as? [String: Any],
           let raw = dict["habit_type"] as? String,
           raw != type.rawValue {
            assertionFailure("Habit type persistence mismatch: expected \(type.rawValue) got \(raw)")
        }
#endif
    }

    private func ensureTrackGoalExists(habitId: UUID) async throws {
        let result = try await client.from("habit_track_goal")
            .select("habit_id")
            .eq("habit_id", value: habitId.uuidString)
            .limit(1)
            .execute()
#if DEBUG
        if let arr = try? JSONSerialization.jsonObject(with: result.data) as? [[String: Any]], arr.isEmpty {
            assertionFailure("Missing habit_track_goal row for habit \(habitId)")
        }
#endif
    }

    private func requiresAuxiliaryRow(for type: HabitType) -> Bool {
        switch type {
        case .schedule, .timer, .track:
            return true
        }
    }

    private func upsertRecurrence(for habitId: UUID, selectedDays: Set<Int>) async throws {
        let frequency = HabitInsertPayload.frequencyType(from: selectedDays) ?? "daily"

        // Run recurrence upsert and days replacement in parallel
        // The days table has a FK to habit_id, not to habit_recurrences, so these can run concurrently
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
        struct Recurrence: Encodable { let habit_id: String; let frequency: String }
                try await self.client.from("habit_recurrences")
            .upsert(Recurrence(habit_id: habitId.uuidString, frequency: frequency), onConflict: "habit_id")
            .execute()
            }

            group.addTask {
                try await self.replaceRecurrenceDays(for: habitId, with: selectedDays)
            }

            try await group.waitForAll()
        }
    }

    private func replaceRecurrenceDays(for habitId: UUID, with days: Set<Int>) async throws {
        _ = try await client.from("habit_recurrence_days")
            .delete()
            .eq("habit_id", value: habitId.uuidString)
            .execute()

        let normalized = days.sorted()
        guard normalized.count > 0 && normalized.count < 7 else { return }
        struct Day: Encodable { let habit_id: String; let dow: Int16 }
        let rows = normalized.map { Day(habit_id: habitId.uuidString, dow: Int16($0)) }
        try await client.from("habit_recurrence_days").insert(rows).execute()
    }

    /// Upserts or deletes the reminder for a habit based on the draft settings.
    private func upsertReminder(for habitId: UUID, with draft: HabitDraft) async throws {
        // Use lowercase UUID to match PostgreSQL's normalization
        let habitIdStr = habitId.uuidString.lowercased()

        // If reminder is off, delete any existing reminder
        guard draft.reminderOn else {
            _ = try? await client.from("habit_reminders")
                .delete()
                .eq("habit_id", value: habitIdStr)
                .execute()
            #if DEBUG
            print("🗑️ [HabitService] Deleted reminder for habit \(habitId)")
            #endif
            return
        }

        // Get the time from reminderAt, fallback to fromTime (for schedule habits),
        // or use 9:00 AM as a default for Track/Timer habits that don't have a fromTime
        let time: DateComponents
        if let reminderAt = draft.reminderAt {
            time = reminderAt
        } else if let fromTime = draft.fromTime {
            time = fromTime
        } else {
            // Default to 9:00 AM for Track/Timer habits
            time = DateComponents(hour: 9, minute: 0)
        }
        
        guard let atTime = HabitInsertPayload.timeString(from: time) else {
            #if DEBUG
            print("⚠️ [HabitService] Failed to create time string for reminder")
            #endif
            return
        }

        struct ReminderInsert: Encodable {
            let habit_id: String
            let at_time: String
            let enabled: Bool
        }
        
        struct ReminderUpdate: Encodable {
            let at_time: String
            let enabled: Bool
        }

        do {
            // First check if a reminder already exists
            let existingRes = try await client.from("habit_reminders")
                .select("habit_id")
                .eq("habit_id", value: habitIdStr)
                .limit(1)
                .execute()
            
            let existingArr = try? JSONSerialization.jsonObject(with: existingRes.data) as? [[String: Any]]
            let reminderExists = !(existingArr?.isEmpty ?? true)
            
            if reminderExists {
                // Update existing reminder
                _ = try await client.from("habit_reminders")
                    .update(ReminderUpdate(at_time: atTime, enabled: true))
                    .eq("habit_id", value: habitIdStr)
                    .execute()
                
                #if DEBUG
                print("📅 [HabitService] Updated reminder for habit \(habitId): at_time=\(atTime)")
                #endif
            } else {
                // Insert new reminder
                _ = try await client.from("habit_reminders")
                    .insert(ReminderInsert(habit_id: habitIdStr, at_time: atTime, enabled: true))
                    .execute()
                
                #if DEBUG
                print("📅 [HabitService] Inserted reminder for habit \(habitId): at_time=\(atTime)")
                #endif
            }
        } catch {
            #if DEBUG
            print("❌ [HabitService] Failed to save reminder for habit \(habitId): \(error)")
            #endif
            // Re-throw the error so it surfaces properly
            throw error
        }
    }

    // MARK: - Delete

    /// Deletes a habit and all its related data (schedule, timer, track goal, recurrence, occurrences, progress).
    /// Relies on FK cascade for occurrences → progress; removes other children explicitly.
    func deleteHabit(id: UUID) async throws {
        guard getCurrentUserId() != nil else { throw ServiceError.notAuthenticated }

        let habitIdStr = id.uuidString

        // Delete child tables in order (most dependent first)
        // These may fail silently if no rows exist, which is fine.
        // Progress is deleted via ON DELETE CASCADE from habit_occurrences → habit_progress.

        // 1. Delete occurrences (will cascade progress)
        _ = try? await client.from("habit_occurrences")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        // 3. Delete recurrence days
        _ = try? await client.from("habit_recurrence_days")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        // 4. Delete recurrence
        _ = try? await client.from("habit_recurrences")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        // 5. Delete type-specific tables
        _ = try? await client.from("habit_schedule")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        _ = try? await client.from("habit_timer")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        _ = try? await client.from("habit_track_goal")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        // 6. Delete reminders
        _ = try? await client.from("habit_reminders")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        // 7. Finally, delete the habit itself (this one must succeed)
        try await client.from("habits")
            .delete()
            .eq("id", value: habitIdStr)
            .execute()

#if DEBUG
        print("✅ [HabitService] Deleted habit \(id) and all related data")
#endif
    }
}


