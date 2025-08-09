import Foundation

struct TodaysVisionData: Identifiable {
    let id: UUID
    let vision: VisionModel
    let todaysPost: SupabaseManager.PostModel?
    
    var isCompleted: Bool {
        return todaysPost != nil
    }
} 