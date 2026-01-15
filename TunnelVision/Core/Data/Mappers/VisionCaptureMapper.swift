import Foundation

enum VisionCaptureMapper {

    private static let iso8601Formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let iso8601FallbackFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    static func toDomain(_ dto: PublicSchema.VisionCapturesSelect) -> VisionCapture {
        VisionCapture(
            id: dto.id,
            userId: dto.userId,
            visionGroupId: dto.visionGroupId,
            dayKey: dto.dayKey,
            createdAt: parseDate(dto.createdAt)
        )
    }

    private static func parseDate(_ dateString: String) -> Date {
        iso8601Formatter.date(from: dateString)
            ?? iso8601FallbackFormatter.date(from: dateString)
            ?? Date()
    }
}
