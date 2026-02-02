import SwiftUI
import Observation

/// ViewModel for the streak detail sheet, managing streak data and calendar state.
@MainActor
@Observable
final class StreakDetailViewModel {
    
    // MARK: - Published Properties
    
    var streakCount: Int
    var currentMonth: Date
    var isLoading: Bool = false
    
    var monthYearString: String {
        AppFormatters.monthYear.string(from: currentMonth)
    }
    
    var calendarRows: [[CalendarDay]] {
        CalendarLogic.generateCalendarRows(
            currentMonth: currentMonth,
            activityDays: activityDays,
            currentStreakDays: currentStreakDays
        )
    }
    
    /// Set of date keys (yyyy-MM-dd) representing ALL days with activity (habit completions)
    private(set) var activityDays: Set<String> = []
    
    /// Set of date keys for the current consecutive streak (for highlighting differently if needed)
    private(set) var currentStreakDays: Set<String> = []
    
    // MARK: - Private Properties
    
    private let queryService: HabitQueryServiceProtocol
    private let loginStreakService: AuthLoginStreakServiceProtocol
    
    // Uses centralized AppFormatters.dayKey instead of local formatter
    
    // MARK: - Init
    
    init(
        streakCount: Int,
        queryService: HabitQueryServiceProtocol,
        loginStreakService: AuthLoginStreakServiceProtocol
    ) {
        self.streakCount = streakCount
        self.currentMonth = Date()
        self.queryService = queryService
        self.loginStreakService = loginStreakService
        self.currentStreakDays = CalendarLogic.calculateCurrentStreakDays(streakCount: streakCount)
        loadActivityDays()
        recalculateStreakIfNeeded()
    }
    
    /// Recalculates streak from habit completion history to fix incorrect counts.
    private func recalculateStreakIfNeeded() {
        Task {
            do {
                let correctedStreak = try await loginStreakService.recalculateStreak()
                await MainActor.run {
                    if correctedStreak != self.streakCount {
                        #if DEBUG
                        print("🔄 [StreakDetailVM] Streak corrected: \(self.streakCount) → \(correctedStreak)")
                        #endif
                        self.streakCount = correctedStreak
                        self.currentStreakDays = CalendarLogic.calculateCurrentStreakDays(streakCount: correctedStreak)
                    }
                }
            } catch {
                #if DEBUG
                print("⚠️ [StreakDetailVM] Failed to recalculate streak: \(error)")
                #endif
            }
        }
    }
    
    // MARK: - Actions
    
    /// Navigate to previous month
    func previousMonth() {
        withAnimation(.easeInOut(duration: 0.3)) {
            currentMonth = Calendar.current.date(byAdding: .month, value: -1, to: currentMonth) ?? currentMonth
        }
        // Reload activity days for new month range if needed
        loadActivityDays()
    }
    
    /// Navigate to next month
    func nextMonth() {
        withAnimation(.easeInOut(duration: 0.3)) {
            currentMonth = Calendar.current.date(byAdding: .month, value: 1, to: currentMonth) ?? currentMonth
        }
        // Reload activity days for new month range if needed
        loadActivityDays()
    }
    
    /// Generate share content for the streak
    func generateShareContent() -> String {
        "I'm on a \(streakCount) day streak on TunnelVision! 🔥"
    }
    
    // MARK: - Private Methods
    
    /// Load all activity days (days with completed habits) from the database
    private func loadActivityDays() {
        isLoading = true
        
        Task {
            do {
                let days = try await fetchAllActivityDays()
                await MainActor.run {
                    // Merge with current streak days
                    self.activityDays = days.union(self.currentStreakDays)
                    self.isLoading = false
                }
            } catch {
                #if DEBUG
                print("⚠️ [StreakDetailVM] Failed to load activity days: \(error)")
                #endif
                await MainActor.run {
                    // Keep last known activity days if available; otherwise fallback to current streak days.
                    let fallback = self.activityDays.isEmpty
                        ? self.currentStreakDays
                        : self.activityDays.union(self.currentStreakDays)
                    self.activityDays = fallback
                    self.isLoading = false
                }
            }
        }
    }
    
    /// Fetches all days where user completed at least one habit
    private func fetchAllActivityDays() async throws -> Set<String> {
        // Get date range: 6 months ago to today
        let calendar = Calendar.current
        let today = Date()
        guard let sixMonthsAgo = calendar.date(byAdding: .month, value: -6, to: today) else {
            return []
        }

        let activityDays = try await queryService.loadActivityDays(from: sixMonthsAgo, to: today)

        #if DEBUG
        let fromDateKey = sixMonthsAgo.toDayKey()
        let toDateKey = today.toDayKey()
        print("📅 [StreakDetailVM] Loaded \(activityDays.count) activity days from \(fromDateKey) to \(toDateKey)")
        #endif

        return activityDays
    }
}
