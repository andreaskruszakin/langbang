import SwiftUI

// MARK: - Helpers Extension

/// Thin extension that delegates display logic to ViewModel
/// Views should remain "dumb" - all business logic lives in ViewModel
extension HabitsView {
    
    // MARK: - ViewModel Delegation
    
    /// Date range for horizontal pager (delegates to ViewModel)
    var pageableDates: [Date] { viewModel.pageableDates }
    
    /// Returns display title for a date (delegates to ViewModel)
    func titleFor(_ date: Date) -> String { viewModel.titleFor(date) }
}
