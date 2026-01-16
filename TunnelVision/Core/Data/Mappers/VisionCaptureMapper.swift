import Foundation

enum VisionCaptureMapper {
    // Uses centralized AppDateFormatters from Core/Utils/DateFormatters.swift

    static func toDomain(_ dto: PublicSchema.VisionCapturesSelect) -> VisionCapture {
        VisionCapture(
            id: dto.id,
            userId: dto.userId,
            visionGroupId: dto.visionGroupId,
            dayKey: dto.dayKey,
            createdAt: dto.createdAt.iso8601ToDate() ?? Date()
        )
    }
}
