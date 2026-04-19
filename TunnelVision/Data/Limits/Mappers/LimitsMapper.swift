import Foundation

enum LimitsMapper {

    // MARK: - Daily Limits

    static func toDomain(_ dto: DailyLimitSelectDTO) -> DailyLimit {
        DailyLimit(
            id: dto.id,
            appName: dto.appName,
            appIconName: nil,
            minutesPerDay: dto.minutesPerDay,
            activeDays: Set(dto.activeDays.compactMap { Weekday(rawValue: $0) }),
            appTokens: dto.appTokens,
            categoryTokens: dto.categoryTokens,
            webDomainTokens: dto.webDomainTokens ?? []
        )
    }

    // MARK: - Focus Schedules

    static func toDomain(_ dto: FocusScheduleSelectDTO, apps: [FocusScheduleAppSelectDTO]) -> FocusSchedule {
        FocusSchedule(
            id: dto.id,
            name: dto.name,
            emoji: dto.emoji,
            blockedApps: apps.map { toDomain($0) },
            startTime: DateComponents(hour: dto.startHour, minute: dto.startMinute),
            endTime: DateComponents(hour: dto.endHour, minute: dto.endMinute),
            activeDays: Set(dto.activeDays.compactMap { Weekday(rawValue: $0) }),
            isActive: dto.isActive
        )
    }

    static func toDomain(_ dto: FocusScheduleAppSelectDTO) -> BlockedAppInfo {
        BlockedAppInfo(
            id: dto.id,
            appName: dto.appName,
            appIconName: nil,
            activeDays: Set(Weekday.allCases),
            appTokens: dto.appTokens,
            categoryTokens: dto.categoryTokens,
            webDomainTokens: dto.webDomainTokens ?? []
        )
    }

    // MARK: - Always Blocked Apps

    static func toDomain(_ dto: AlwaysBlockedAppSelectDTO) -> BlockedAppInfo {
        BlockedAppInfo(
            id: dto.id,
            appName: dto.appName,
            appIconName: nil,
            activeDays: Set(dto.activeDays.compactMap { Weekday(rawValue: $0) }),
            appTokens: dto.appTokens,
            categoryTokens: dto.categoryTokens,
            webDomainTokens: dto.webDomainTokens ?? []
        )
    }

    // MARK: - Unlock Requests

    static func toDomain(_ dto: UnlockRequestSelectDTO) -> UnlockRequestRow {
        UnlockRequestRow(
            id: dto.id,
            requesterId: dto.requesterId,
            approverId: dto.approverId,
            requestedApplicationToken: dto.requestedApplicationToken,
            requestedCategoryToken: dto.requestedCategoryToken,
            timeRequestedMinutes: dto.timeRequestedMinutes,
            pleaMessage: dto.pleaMessage,
            responseMessage: dto.responseMessage,
            status: dto.status,
            createdAt: dto.createdAt.iso8601ToDateOrNow(),
            updatedAt: dto.updatedAt.iso8601ToDateOrNow()
        )
    }
}
