import Foundation

enum UserReportMapper {
    static func toDomain(_ dto: PublicSchema.UserReportsSelect) -> UserReport {
        return UserReport(
            id: dto.id,
            reporterId: dto.reporterId,
            reportedUserId: dto.reportedUserId,
            reason: dto.reason,
            details: dto.details,
            createdAt: parseDate(dto.createdAt ?? "")
        )
    }

    static func toInsertDTO(_ report: UserReport) -> PublicSchema.UserReportsInsert {
        return PublicSchema.UserReportsInsert(
            createdAt: nil, // Server-side default
            details: report.details,
            id: report.id,
            reason: report.reason,
            reportedUserId: report.reportedUserId,
            reporterId: report.reporterId
        )
    }

    private static func parseDate(_ dateString: String) -> Date {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: dateString) {
            return date
        }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: dateString) ?? Date()
    }
}
