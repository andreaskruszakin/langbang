import SwiftUI

// MARK: - Progress View Helpers

/// Thin extension that delegates all logic to ViewModel
/// Views should remain "dumb" - all business logic lives in ViewModel
extension HabitDetailView {
    
    // MARK: - ViewModel Delegation
    
    /// Whether to show the progress card
    var hasProgressToShow: Bool { vm.hasProgressToShow }

    /// Whether to show Apple Health summary card
    var shouldShowHealthSummaryCard: Bool { vm.shouldShowHealthSummaryCard }

    var healthSummaryMetricTitle: String { vm.healthSummaryMetricTitle }
    var healthSummaryValueText: String { vm.healthSummaryValueText }
    var healthSummaryUnitText: String { vm.healthSummaryUnitText }
    var healthSummaryProgress: Double { vm.healthSummaryProgress }
    
    /// Check if schedule/timer habit is active (started)
    var isScheduleOrTimerActive: Bool { vm.isScheduleOrTimerActive }
    
    /// Check if schedule/timer habit is upcoming (not started)
    var isScheduleOrTimerUpcoming: Bool { vm.isScheduleOrTimerUpcoming }

    /// True when the habit is a schedule type
    var isScheduleHabit: Bool { vm.isScheduleHabit }
    
    /// Progress card kind from ViewModel
    var progressCardKind: ProgressCardKind { vm.progressCardKind }
    
    /// Progress label from ViewModel
    var progressLabel: String { vm.progressLabel }
    
    // MARK: - Time Formatting (convenience wrappers)
    
    /// Format time interval as "Xh Xm" or "Xm"
    func formatTimeUntil(_ interval: TimeInterval) -> String {
        vm.formatTimeUntil(interval)
    }
    
    /// Format duration as "Xh Xm" for display
    func formatDuration(_ seconds: TimeInterval) -> String {
        vm.formatDuration(seconds)
    }
}
