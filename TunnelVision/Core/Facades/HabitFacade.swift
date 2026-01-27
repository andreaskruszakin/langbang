import Foundation

public protocol HabitFacade: AnyObject {
    var queryService: HabitQueryService { get }
}
