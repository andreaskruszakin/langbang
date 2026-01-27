import Foundation

final class HabitFacadeImpl: HabitFacade {
    let queryService: HabitQueryService
    
    init(queryService: HabitQueryService) {
        self.queryService = queryService
    }
}
