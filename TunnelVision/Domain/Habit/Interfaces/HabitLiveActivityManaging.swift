import Foundation

@MainActor
public protocol HabitLiveActivityManaging: AnyObject {
    func startOrUpdate(for instance: HabitInstance) async
    func end(habitId: UUID) async
    func endAll() async
}
