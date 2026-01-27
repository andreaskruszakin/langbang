import Foundation

@MainActor
final class ScheduleBlockingAdapter: ScheduleBlockingService {
    private let manager: ScheduleBlockingManager
    
    init(manager: ScheduleBlockingManager) {
        self.manager = manager
    }
    
    func refreshSchedules() async {
        await manager.syncSchedules()
    }
}
