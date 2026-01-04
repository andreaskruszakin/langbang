import Foundation
import Supabase

// MARK: - Protocol

protocol HabitFeedMappingServiceType {
    func mapRowsToInstances(
        _ rows: [HabitFeedRow],
        selectedDate: Date,
        allowedDays: [UUID: Set<Int16>],
        autoStartHandler: @escaping ([ScheduleAutoStartRequest]) async -> Void
    ) async throws -> [HabitInstance]
}

// MARK: - Feed row data

struct HabitFeedRow {
    let habit_id: UUID
    let user_id: UUID
    let title: String?
    let emoji: String?
    let habit_type: String?
    let timezone: String?
    let day_key: String
    let start_at: Date?
    let end_at: Date?
    let updated_at: Date?
    let progress_updated_at: Date?
    let value: Double?
    let unit: String?
    let completed: Bool?
    let is_skipped: Bool?
    let completed_at: Date?
}

// MARK: - Implementation

final class HabitFeedMappingService: HabitFeedMappingServiceType {
    private let client: SupabaseClient
    private let cache = MappingLookupCache()

    init(client: SupabaseClient = SupabaseManager.shared.client) {
        self.client = client
    }

    func mapRowsToInstances(
        _ rows: [HabitFeedRow],
        selectedDate: Date,
        allowedDays: [UUID: Set<Int16>],
        autoStartHandler: @escaping ([ScheduleAutoStartRequest]) async -> Void
    ) async throws -> [HabitInstance] {
        guard !rows.isEmpty else { return [] }
        let habitIds = Array(Set(rows.map { $0.habit_id }))
        async let goalsAsync = fetchTrackGoalsMap(habitIds: habitIds)
        async let timersAsync = fetchTimersMap(habitIds: habitIds)
        async let schedulesAsync = fetchScheduleWindowsMap(habitIds: habitIds)
        async let visionGroupsAsync = fetchHabitVisionGroupMap(habitIds: habitIds)
        let (goals, timers, schedules, visionGroups) = try await (goalsAsync, timersAsync, schedulesAsync, visionGroupsAsync)

        let isViewingToday = Date.tv_calendar.isDateInToday(selectedDate)
        var autoStartRequests: [ScheduleAutoStartRequest] = []

        let mapped = rows.map { r -> HabitInstance in
            let type = HabitType(rawValue: r.habit_type ?? "") ?? .schedule
            let name = (r.title?.isEmpty == false ? r.title! : "")
            let emoji = r.emoji ?? ""
            let timezone = TimeZone(identifier: r.timezone ?? "") ?? TimeZone.current
            var startAt = r.start_at
            var endAt = r.end_at
            var hasBeenStarted = false
            let isCompleted = r.completed ?? false
            let isSkipped = r.is_skipped ?? false
            let dayStart = HabitDateFormatter.localDayStart(for: selectedDate, timezone: timezone)
            let visionGroupId = visionGroups[r.habit_id] ?? nil

            let progress: HabitProgress = computeProgress(
                type: type,
                row: r,
                goals: goals,
                timers: timers,
                schedules: schedules,
                dayStart: dayStart,
                isCompleted: isCompleted,
                isViewingToday: isViewingToday,
                startAt: &startAt,
                endAt: &endAt,
                hasBeenStarted: &hasBeenStarted,
                autoStartRequests: &autoStartRequests
            )

            let recurrence = allowedDays[r.habit_id].map { Set($0.map(Int.init)) } ?? []
            var instance = HabitInstance(
                id: r.habit_id,
                visionGroupId: visionGroupId,
                name: name,
                emoji: emoji,
                type: type,
                startAt: startAt,
                endAt: endAt,
                progress: progress,
                completed: isCompleted,
                skipped: isSkipped,
                friends: [],
                hasBeenStarted: hasBeenStarted,
                recurrenceDays: recurrence
            )
            instance.occurrenceUpdatedAt = r.updated_at
            instance.progressUpdatedAt = r.progress_updated_at
            return instance
        }.sorted { (a, b) in
            switch (a.startAt, b.startAt) {
            case let (x?, y?):
                // Primary sort by start time
                if x != y { return x < y }
                // Secondary sort by name for stable ordering when times are equal
                if a.name != b.name { return a.name < b.name }
                // Tertiary sort by ID as final tiebreaker
                return a.id.uuidString < b.id.uuidString
            case (_?, nil): return true
            case (nil, _?): return false
            default:
                // Both nil - sort by name, then ID
                if a.name != b.name { return a.name < b.name }
                return a.id.uuidString < b.id.uuidString
            }
        }

        if !autoStartRequests.isEmpty {
            Task.detached {
                await autoStartHandler(autoStartRequests)
            }
        }

        return mapped
    }

    // MARK: - Progress computation

    struct ScheduleWindow { let fromSeconds: Int; let toSeconds: Int }

    private func computeProgress(
        type: HabitType,
        row: HabitFeedRow,
        goals: [UUID: Int],
        timers: [UUID: Int],
        schedules: [UUID: ScheduleWindow],
        dayStart: Date?,
        isCompleted: Bool,
        isViewingToday: Bool,
        startAt: inout Date?,
        endAt: inout Date?,
        hasBeenStarted: inout Bool,
        autoStartRequests: inout [ScheduleAutoStartRequest]
    ) -> HabitProgress {
        switch type {
        case .track:
            let total = goals[row.habit_id] ?? 1
            let done = Int((row.value ?? 0).rounded())
            return .reps(done: max(0, min(total, done)), total: total)
        case .timer:
            let total = timers[row.habit_id] ?? 0
            let rawValue = row.value ?? 0
            let progressed: Int
            if row.unit == "percent" {
                progressed = Int((rawValue / 100.0) * Double(total))
            } else {
                progressed = Int(rawValue.rounded())
            }
            let remaining = max(0, total - progressed)
            // Timer is started if start_at is set in the occurrence
            hasBeenStarted = row.start_at != nil
            return .time(total: TimeInterval(total), remaining: TimeInterval(remaining))
        case .schedule:
            guard let window = schedules[row.habit_id], let dayMidnight = dayStart else {
                let done = isCompleted ? 1 : 0
                return .reps(done: done, total: 1)
            }
            let scheduledStartDate = dayMidnight.addingTimeInterval(TimeInterval(window.fromSeconds))
            var scheduledEndDate = dayMidnight.addingTimeInterval(TimeInterval(window.toSeconds))
            // If end time is before start time, it spans midnight → add 24 hours
            if scheduledEndDate <= scheduledStartDate {
                scheduledEndDate = scheduledEndDate.addingTimeInterval(86400) // 24 hours
            }
            let plannedDuration = scheduledEndDate.timeIntervalSince(scheduledStartDate)
            
            // Check if habit was started early (before scheduled start)
            // If so, use the actual start time for duration calculation
            let actualStartDate: Date
            let wasActuallyStarted: Bool
            let isLateStart: Bool
            if let occurrenceStart = row.start_at {
                wasActuallyStarted = true
                if occurrenceStart < scheduledStartDate {
                    // Early start: use actual start time, extend total duration
                    actualStartDate = occurrenceStart
                    startAt = occurrenceStart
                    isLateStart = false
                } else if occurrenceStart > scheduledEndDate {
                    // LATE START (after schedule ended): use occurrence start + planned duration
                    // This supports make-up sessions for undone/reset habits
                    actualStartDate = occurrenceStart
                    startAt = occurrenceStart
                    isLateStart = true
                } else {
                    // Started within schedule window: anchor to scheduled start time
                    // This keeps the window fixed even if the user starts late.
                    actualStartDate = scheduledStartDate
                    startAt = scheduledStartDate
                    isLateStart = false
                }
            } else {
                // Not started yet: use scheduled start time for duration calculation
                // Set startAt to scheduled time for display purposes (countdown, time range)
                actualStartDate = scheduledStartDate
                if startAt == nil {
                    startAt = scheduledStartDate
                }
                wasActuallyStarted = false
                isLateStart = false
            }
            hasBeenStarted = wasActuallyStarted
            
            // Determine effective end date
            // For late starts, use actualStart + planned duration (not scheduled end)
            // For normal/early starts, use scheduled end (extended if early)
            let effectiveEndDate: Date
            if isLateStart {
                // Late start: end = actual start + planned duration
                effectiveEndDate = actualStartDate.addingTimeInterval(plannedDuration)
            } else {
                // Normal/early: use scheduled end
                effectiveEndDate = scheduledEndDate
            }
            
            // Auto-start the occurrence if we're within the schedule window
            if isViewingToday && !isCompleted && row.start_at == nil {
                let now = Date()
                if now >= scheduledStartDate && now < scheduledEndDate {
                    autoStartRequests.append(.init(habitId: row.habit_id, dayKey: row.day_key, startAt: scheduledStartDate))
                }
            }
            
            // Total duration: from actual start to effective end
            let total = effectiveEndDate.timeIntervalSince(actualStartDate)
            let now = Date()
            let remaining: TimeInterval
            if now < actualStartDate { remaining = total }
            else if now >= effectiveEndDate { remaining = 0 }
            else { remaining = effectiveEndDate.timeIntervalSince(now) }
            if endAt == nil { endAt = effectiveEndDate }
            return .time(total: total, remaining: remaining)
        }
    }

    // MARK: - Batch lookups (with short-lived cache)

    private func fetchTrackGoalsMap(habitIds: [UUID]) async throws -> [UUID: Int] {
        guard !habitIds.isEmpty else { return [:] }
        // Check cache for already-fetched habits
        var result: [UUID: Int] = [:]
        var missing: [UUID] = []
        for id in habitIds {
            if let cached = await cache.getGoal(for: id) { result[id] = cached }
            else { missing.append(id) }
        }
        guard !missing.isEmpty else { return result }
        
        let res = try await client.from("habit_track_goal")
            .select("habit_id,goal_value")
            .in("habit_id", values: missing.map { $0.uuidString })
            .execute()
        struct Row: Decodable { let habit_id: UUID; let goal_value: Int }
        let arr = try JSONDecoder.tv().decode([Row].self, from: res.data)
        for row in arr {
            result[row.habit_id] = row.goal_value
            await cache.setGoal(row.goal_value, for: row.habit_id)
        }
        return result
    }

    private func fetchTimersMap(habitIds: [UUID]) async throws -> [UUID: Int] {
        guard !habitIds.isEmpty else { return [:] }
        var result: [UUID: Int] = [:]
        var missing: [UUID] = []
        for id in habitIds {
            if let cached = await cache.getTimer(for: id) { result[id] = cached }
            else { missing.append(id) }
        }
        guard !missing.isEmpty else { return result }
        
        let res = try await client.from("habit_timer")
            .select("habit_id,duration_seconds")
            .in("habit_id", values: missing.map { $0.uuidString })
            .execute()
        struct Row: Decodable { let habit_id: UUID; let duration_seconds: Int }
        let arr = try JSONDecoder.tv().decode([Row].self, from: res.data)
        for row in arr {
            result[row.habit_id] = row.duration_seconds
            await cache.setTimer(row.duration_seconds, for: row.habit_id)
        }
        return result
    }

    private func fetchScheduleWindowsMap(habitIds: [UUID]) async throws -> [UUID: ScheduleWindow] {
        guard !habitIds.isEmpty else { return [:] }
        var result: [UUID: ScheduleWindow] = [:]
        var missing: [UUID] = []
        for id in habitIds {
            if let cached = await cache.getSchedule(for: id) { result[id] = cached }
            else { missing.append(id) }
        }
        guard !missing.isEmpty else { return result }
        
        let res = try await client.from("habit_schedule")
            .select("habit_id,from_time,to_time")
            .in("habit_id", values: missing.map { $0.uuidString })
            .execute()
        struct Row: Decodable { let habit_id: UUID; let from_time: String; let to_time: String }
        let arr = try JSONDecoder.tv().decode([Row].self, from: res.data)
        for row in arr {
            guard let from = HabitDateFormatter.secondsSinceMidnight(row.from_time),
                  let to = HabitDateFormatter.secondsSinceMidnight(row.to_time) else { continue }
            let window = ScheduleWindow(fromSeconds: from, toSeconds: to)
            result[row.habit_id] = window
            await cache.setSchedule(window, for: row.habit_id)
        }
        return result
    }

    private func fetchHabitVisionGroupMap(habitIds: [UUID]) async throws -> [UUID: UUID?] {
        guard !habitIds.isEmpty else { return [:] }
        var result: [UUID: UUID?] = [:]
        var missing: [UUID] = []
        for id in habitIds {
            if let cached = await cache.getVisionGroup(for: id) { result[id] = cached }
            else { missing.append(id) }
        }
        guard !missing.isEmpty else { return result }
        
        let res = try await client.from("habits")
            .select("id,vision_group_id")
            .in("id", values: missing.map { $0.uuidString })
            .execute()
        struct Row: Decodable { let id: UUID; let vision_group_id: UUID? }
        let arr = try JSONDecoder.tv().decode([Row].self, from: res.data)
        for row in arr {
            result[row.id] = row.vision_group_id
            await cache.setVisionGroup(row.vision_group_id, for: row.id)
        }
        return result
    }
}

// MARK: - Mapping Lookup Cache

private actor MappingLookupCache {
    private struct Entry<T> { let value: T; let cachedAt: Date }
    private var goals: [UUID: Entry<Int>] = [:]
    private var timers: [UUID: Entry<Int>] = [:]
    private var schedules: [UUID: Entry<HabitFeedMappingService.ScheduleWindow>] = [:]
    private var visionGroups: [UUID: Entry<UUID?>] = [:]
    private let ttl: TimeInterval = 5 // 5-second TTL for in-cycle caching

    private func isValid<T>(_ entry: Entry<T>?) -> Bool {
        guard let e = entry else { return false }
        return Date().timeIntervalSince(e.cachedAt) < ttl
    }

    func getGoal(for id: UUID) -> Int? {
        isValid(goals[id]) ? goals[id]?.value : nil
    }
    func setGoal(_ value: Int, for id: UUID) {
        goals[id] = Entry(value: value, cachedAt: Date())
    }

    func getTimer(for id: UUID) -> Int? {
        isValid(timers[id]) ? timers[id]?.value : nil
    }
    func setTimer(_ value: Int, for id: UUID) {
        timers[id] = Entry(value: value, cachedAt: Date())
    }

    func getSchedule(for id: UUID) -> HabitFeedMappingService.ScheduleWindow? {
        isValid(schedules[id]) ? schedules[id]?.value : nil
    }
    func setSchedule(_ value: HabitFeedMappingService.ScheduleWindow, for id: UUID) {
        schedules[id] = Entry(value: value, cachedAt: Date())
    }

    func getVisionGroup(for id: UUID) -> UUID?? {
        isValid(visionGroups[id]) ? visionGroups[id]?.value : nil
    }
    func setVisionGroup(_ value: UUID?, for id: UUID) {
        visionGroups[id] = Entry(value: value, cachedAt: Date())
    }
}
