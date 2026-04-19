import Foundation
import Supabase

public final class RemoteLimitsRepository: LimitsRepositoryProtocol {
    private let client: SupabaseClient

    public init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - Daily Limits

    public func fetchDailyLimits(userId: UUID) async throws -> [DailyLimit] {
        do {
            DBCallCounter.increment()
            let dtos: [DailyLimitSelectDTO] = try await client
                .from("daily_limits")
                .select()
                .eq("user_id", value: userId.uuidString.lowercased())
                .order("created_at")
                .execute()
                .value
            return dtos.map(LimitsMapper.toDomain)
        } catch {
            throw error.asDomainError
        }
    }

    // MARK: - Public Habit Completion

    public func fetchPublicHabitCompletions(userId: UUID, dayKey: String) async throws -> [(habitId: UUID, completed: Bool)] {
        struct CompletionRow: Decodable {
            let habitId: UUID
            let completed: Bool?

            enum CodingKeys: String, CodingKey {
                case habitId = "habit_id"
                case completed
            }
        }

        do {
            DBCallCounter.increment()
            let rows: [CompletionRow] = try await client
                .from("v_habit_occurrences_progress")
                .select("habit_id, completed")
                .eq("user_id", value: userId.uuidString.lowercased())
                .eq("day_key", value: dayKey)
                .execute()
                .value
            return rows.map { ($0.habitId, $0.completed ?? false) }
        } catch {
            throw error.asDomainError
        }
    }

    // MARK: - Daily Limits CRUD

    public func createDailyLimit(userId: UUID, appName: String, appBundleId: String?, minutesPerDay: Int, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String], webDomainTokens: [String]) async throws -> DailyLimit {
        let insert = DailyLimitInsertDTO(
            userId: userId,
            appName: appName,
            appBundleId: appBundleId,
            minutesPerDay: minutesPerDay,
            activeDays: activeDays.map(\.rawValue).sorted(),
            appTokens: appTokens,
            categoryTokens: categoryTokens,
            webDomainTokens: webDomainTokens
        )
        do {
            DBCallCounter.increment()
            let dto: DailyLimitSelectDTO = try await client
                .from("daily_limits")
                .insert(insert)
                .select()
                .single()
                .execute()
                .value
            return LimitsMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func deleteDailyLimit(id: UUID) async throws {
        do {
            DBCallCounter.increment()
            try await client
                .from("daily_limits")
                .delete()
                .eq("id", value: id.uuidString.lowercased())
                .execute()
        } catch {
            throw error.asDomainError
        }
    }

    // MARK: - Focus Schedules

    public func fetchFocusSchedules(userId: UUID) async throws -> [FocusSchedule] {
        do {
            DBCallCounter.increment()
            let scheduleDTOs: [FocusScheduleSelectDTO] = try await client
                .from("focus_schedules")
                .select()
                .eq("user_id", value: userId.uuidString.lowercased())
                .order("created_at")
                .execute()
                .value

            guard !scheduleDTOs.isEmpty else { return [] }

            let scheduleIds = scheduleDTOs.map { $0.id.uuidString.lowercased() }

            DBCallCounter.increment()
            let appDTOs: [FocusScheduleAppSelectDTO] = try await client
                .from("focus_schedule_apps")
                .select()
                .in("schedule_id", values: scheduleIds)
                .execute()
                .value

            let appsByScheduleId = Dictionary(grouping: appDTOs, by: \.scheduleId)

            return scheduleDTOs.map { schedule in
                LimitsMapper.toDomain(schedule, apps: appsByScheduleId[schedule.id] ?? [])
            }
        } catch {
            throw error.asDomainError
        }
    }

    public func createFocusSchedule(
        userId: UUID, name: String, emoji: String,
        startHour: Int, startMinute: Int, endHour: Int, endMinute: Int,
        activeDays: Set<Weekday>, blockedApps: [(name: String, bundleId: String?, appTokens: [String], categoryTokens: [String], webDomainTokens: [String])]
    ) async throws -> FocusSchedule {
        let scheduleInsert = FocusScheduleInsertDTO(
            userId: userId, name: name, emoji: emoji,
            startHour: startHour, startMinute: startMinute,
            endHour: endHour, endMinute: endMinute,
            activeDays: activeDays.map(\.rawValue).sorted()
        )
        do {
            DBCallCounter.increment()
            let scheduleDTO: FocusScheduleSelectDTO = try await client
                .from("focus_schedules")
                .insert(scheduleInsert)
                .select()
                .single()
                .execute()
                .value

            var appDTOs: [FocusScheduleAppSelectDTO] = []
            if !blockedApps.isEmpty {
                let appInserts = blockedApps.map { app in
                    FocusScheduleAppInsertDTO(
                        scheduleId: scheduleDTO.id,
                        appName: app.name,
                        appBundleId: app.bundleId,
                        appTokens: app.appTokens,
                        categoryTokens: app.categoryTokens,
                        webDomainTokens: app.webDomainTokens
                    )
                }
                DBCallCounter.increment()
                appDTOs = try await client
                    .from("focus_schedule_apps")
                    .insert(appInserts)
                    .select()
                    .execute()
                    .value
            }

            return LimitsMapper.toDomain(scheduleDTO, apps: appDTOs)
        } catch {
            throw error.asDomainError
        }
    }

    public func updateFocusScheduleActive(id: UUID, isActive: Bool) async throws {
        let update = FocusScheduleActiveUpdateDTO(isActive: isActive)
        do {
            DBCallCounter.increment()
            try await client
                .from("focus_schedules")
                .update(update)
                .eq("id", value: id.uuidString.lowercased())
                .execute()
        } catch {
            throw error.asDomainError
        }
    }

    public func deleteFocusSchedule(id: UUID) async throws {
        do {
            DBCallCounter.increment()
            try await client
                .from("focus_schedules")
                .delete()
                .eq("id", value: id.uuidString.lowercased())
                .execute()
        } catch {
            throw error.asDomainError
        }
    }

    // MARK: - Always Blocked Apps

    public func fetchAlwaysBlockedApps(userId: UUID) async throws -> [BlockedAppInfo] {
        do {
            DBCallCounter.increment()
            let dtos: [AlwaysBlockedAppSelectDTO] = try await client
                .from("always_blocked_apps")
                .select()
                .eq("user_id", value: userId.uuidString.lowercased())
                .order("created_at")
                .execute()
                .value
            return dtos.map(LimitsMapper.toDomain)
        } catch {
            throw error.asDomainError
        }
    }

    public func addAlwaysBlockedApp(userId: UUID, appName: String, appBundleId: String?, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String], webDomainTokens: [String]) async throws -> BlockedAppInfo {
        let insert = AlwaysBlockedAppInsertDTO(
            userId: userId,
            appName: appName,
            appBundleId: appBundleId,
            activeDays: activeDays.map(\.rawValue).sorted(),
            appTokens: appTokens,
            categoryTokens: categoryTokens,
            webDomainTokens: webDomainTokens
        )
        do {
            DBCallCounter.increment()
            let dto: AlwaysBlockedAppSelectDTO = try await client
                .from("always_blocked_apps")
                .insert(insert)
                .select()
                .single()
                .execute()
                .value
            return LimitsMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func removeAlwaysBlockedApp(id: UUID) async throws {
        do {
            DBCallCounter.increment()
            try await client
                .from("always_blocked_apps")
                .delete()
                .eq("id", value: id.uuidString.lowercased())
                .execute()
        } catch {
            throw error.asDomainError
        }
    }

    // MARK: - Friend Notifications

    private struct LimitRemovalNotificationBody: Encodable {
        let userId: String
        let action: String
        let appName: String?

        enum CodingKeys: String, CodingKey {
            case userId = "user_id"
            case action
            case appName = "app_name"
        }
    }

    private struct LimitRemovalNotificationResponse: Decodable {
        let success: Bool?
        let sent: Int?
    }

    public func notifyFriendsOfLimitChange(userId: UUID, action: String, appName: String?) async throws {
        let body = LimitRemovalNotificationBody(
            userId: userId.uuidString.lowercased(),
            action: action,
            appName: appName
        )
        // Fire-and-forget: decode the response so the typed helper works, but don't surface errors.
        do {
            let _: LimitRemovalNotificationResponse = try await client.functions.invoke(
                "sendLimitRemovalNotification",
                options: .init(body: body)
            )
        } catch {
            #if DEBUG
            print("⚠️ [RemoteLimitsRepository] notifyFriendsOfLimitChange failed: \(error)")
            #endif
        }
    }
}
