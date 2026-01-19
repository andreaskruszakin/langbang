import Foundation

enum UserReportMapper {
    // Uses centralized AppDateFormatters from Core/Utils/DateFormatters.swift

    static func toDomain(_ dto: PublicSchema.UserReportsSelect) -> UserReport {
        UserReport(
            id: dto.id,
            reporterId: dto.reporterId,
            reportedUserId: dto.reportedUserId,
            reason: dto.reason,
            details: dto.details,
            createdAt: (dto.createdAt ?? "").iso8601ToDate() ?? Date()
        )
    }

    static func toInsertDTO(_ report: UserReport) -> PublicSchema.UserReportsInsert {
        PublicSchema.UserReportsInsert(
            createdAt: nil, // Server-side default
            details: report.details,
            id: report.id,
            reason: report.reason,
            reportedUserId: report.reportedUserId,
            reporterId: report.reporterId
        )
    }
}
