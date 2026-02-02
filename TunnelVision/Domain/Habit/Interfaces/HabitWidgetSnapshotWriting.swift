import Foundation

@MainActor
public protocol HabitWidgetSnapshotWriting {
    func refreshToday() async
}
