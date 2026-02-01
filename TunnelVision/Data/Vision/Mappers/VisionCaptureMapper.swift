import Foundation

enum VisionCaptureMapper {
    static func toDomain(_ dto: PublicSchema.VisionCapturesSelect) -> VisionCapture {
        VisionCapture(
            id: dto.id,
            userId: dto.userId,
            visionGroupId: dto.visionGroupId,
            dayKey: dto.dayKey,
            createdAt: dto.createdAt.iso8601ToDateOrNow()
        )
    }
}
