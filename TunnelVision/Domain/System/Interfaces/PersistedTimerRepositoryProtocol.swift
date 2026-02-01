import Foundation

public protocol PersistedTimerRepositoryProtocol: AnyObject {
    func save(_ timer: PersistedTimer)
    func remove(habitId: UUID)
    func getActiveTimers() -> [PersistedTimer]
    func getValidActiveTimers() -> [PersistedTimer]
    func clearAll()
}
