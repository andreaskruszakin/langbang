import Foundation

@MainActor
public protocol HabitWidgetActionProcessing {
    func processPendingActions() async
}
