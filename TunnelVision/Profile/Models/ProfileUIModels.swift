import Foundation

// Lightweight UI models shared across Profile and Post flows

enum PostType {
    case image
    case video
}

struct UserPost: Identifiable {
    let id: UUID
    let backCameraImageUrl: String
    let frontCameraImageUrl: String
    let type: PostType
    let timestamp: Date
    let visionId: UUID
    let userId: UUID
    var likeCount: Int = 0
    var isPinned: Bool = false

    init(from supabasePost: SupabaseManager.PostModel) {
        self.id = supabasePost.id ?? UUID()
        self.backCameraImageUrl = supabasePost.image_url_back
        self.frontCameraImageUrl = supabasePost.image_url_front
        self.type = .image
        self.timestamp = supabasePost.created_at ?? Date()
        self.visionId = supabasePost.vision_id
        self.userId = supabasePost.user_id
        self.likeCount = 0
        self.isPinned = supabasePost.is_pinned ?? false
    }
}

struct Vision: Identifiable {
    let id: UUID
    let visionId: UUID?
    let action: String
    let schedule: String
    let reminder_on: Bool
    let reminder_at: String?
    let recentPhotoUrl: String?
    let streakCount: Int
    let emoji: String?

    init(from visionModel: VisionModel) {
        self.id = UUID()
        self.visionId = visionModel.id
        self.action = visionModel.action
        self.schedule = Vision.formatSchedule(from: visionModel)
        self.reminder_on = visionModel.reminder_on
        self.reminder_at = visionModel.reminder_at
        self.recentPhotoUrl = nil
        self.streakCount = 0
        self.emoji = visionModel.emoji
    }

    func withPhoto(_ photoUrl: String?) -> Vision {
        return Vision(
            id: id,
            visionId: visionId,
            action: action,
            schedule: schedule,
            reminder_on: reminder_on,
            reminder_at: reminder_at,
            recentPhotoUrl: photoUrl,
            streakCount: streakCount,
            emoji: emoji
        )
    }

    private init(id: UUID, visionId: UUID?, action: String, schedule: String, reminder_on: Bool, reminder_at: String?, recentPhotoUrl: String?, streakCount: Int, emoji: String?) {
        self.id = id
        self.visionId = visionId
        self.action = action
        self.schedule = schedule
        self.reminder_on = reminder_on
        self.reminder_at = reminder_at
        self.recentPhotoUrl = recentPhotoUrl
        self.streakCount = streakCount
        self.emoji = emoji
    }

    private static func formatSchedule(from visionModel: VisionModel) -> String {
        let daysArray: [Int] = visionModel.days ?? []
        if daysArray.isEmpty { return "No schedule set" }
        let setDays = Set(daysArray)
        if setDays.count == 7 { return "Daily" }
        if setDays == Set([1,2,3,4,5]) { return "Weekdays" }
        if setDays == Set([6,7]) { return "Weekends" }
        if setDays.count == 1 { return "Weekly" }
        let nameMap: [Int: String] = [1:"Mon",2:"Tue",3:"Wed",4:"Thu",5:"Fri",6:"Sat",7:"Sun"]
        let selected = daysArray.sorted().compactMap { nameMap[$0] }
        return selected.joined(separator: ", ")
    }
}


