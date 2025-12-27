import SwiftUI
import Combine

/// ViewModel for the streak detail sheet, managing streak data and calendar state.
@MainActor
final class StreakDetailViewModel: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var streakCount: Int
    @Published var currentMonth: Date
    @Published var isLoading: Bool = false
    
    /// Set of date keys (yyyy-MM-dd) representing ALL days with activity (habit completions)
    @Published private(set) var activityDays: Set<String> = []
    
    /// Set of date keys for the current consecutive streak (for highlighting differently if needed)
    @Published private(set) var currentStreakDays: Set<String> = []
    
    // MARK: - Computed Properties
    
    /// Formatted month and year string (e.g., "December, 2025")
    var monthYearString: String {
        Self.monthYearFormatter.string(from: currentMonth)
    }
    
    /// Calendar days organized into rows (weeks) for display
    var calendarRows: [[CalendarDay]] {
        generateCalendarRows()
    }
    
    // MARK: - Private Properties
    
    private static let monthYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMMM, yyyy"
        return f
    }()
    
    private static let dayKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = .current
        return f
    }()
    
    // MARK: - Init
    
    init(streakCount: Int) {
        self.streakCount = streakCount
        self.currentMonth = Date()
        calculateCurrentStreakDays()
        loadActivityDays()
        recalculateStreakIfNeeded()
    }
    
    /// Recalculates streak from habit completion history to fix incorrect counts.
    private func recalculateStreakIfNeeded() {
        Task {
            do {
                let correctedStreak = try await LoginStreakService.shared.recalculateStreak()
                await MainActor.run {
                    if correctedStreak != self.streakCount {
                        #if DEBUG
                        print("🔄 [StreakDetailVM] Streak corrected: \(self.streakCount) → \(correctedStreak)")
                        #endif
                        self.streakCount = correctedStreak
                        self.calculateCurrentStreakDays()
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
    
    /// Calculate current streak days (for current consecutive streak only)
    private func calculateCurrentStreakDays() {
        var days = Set<String>()
        let calendar = Calendar.current
        let today = Date()
        
        for i in 0..<streakCount {
            if let date = calendar.date(byAdding: .day, value: -i, to: today) {
                days.insert(Self.dayKeyFormatter.string(from: date))
            }
        }
        
        currentStreakDays = days
    }
    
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
                    // Fallback to just current streak days
                    self.activityDays = self.currentStreakDays
                    self.isLoading = false
                }
            }
        }
    }
    
    /// Fetches all days where user completed at least one habit
    private func fetchAllActivityDays() async throws -> Set<String> {
        guard let userId = SupabaseManager.shared.currentUser?.id else {
            return []
        }
        
        // Get date range: 6 months ago to today
        let calendar = Calendar.current
        let today = Date()
        guard let sixMonthsAgo = calendar.date(byAdding: .month, value: -6, to: today) else {
            return []
        }
        
        let fromDateKey = Self.dayKeyFormatter.string(from: sixMonthsAgo)
        let toDateKey = Self.dayKeyFormatter.string(from: today)
        
        let response = try await SupabaseManager.shared.client
            .from("v_habits_in_progress")
            .select("day_key")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("completed", value: true)
            .gte("day_key", value: fromDateKey)
            .lte("day_key", value: toDateKey)
            .execute()
        
        struct CompletionRow: Decodable {
            let day_key: String
        }
        
        let rows = try JSONDecoder.tv().decode([CompletionRow].self, from: response.data)
        
        #if DEBUG
        print("📅 [StreakDetailVM] Loaded \(rows.count) activity days from \(fromDateKey) to \(toDateKey)")
        #endif
        
        return Set(rows.map { $0.day_key })
    }
    
    /// Generate calendar days organized into rows (weeks)
    private func generateCalendarRows() -> [[CalendarDay]] {
        let calendar = Calendar.current
        
        // Get first day of month
        let components = calendar.dateComponents([.year, .month], from: currentMonth)
        guard let firstOfMonth = calendar.date(from: components) else { return [] }
        
        // Get number of days in month
        guard let range = calendar.range(of: .day, in: .month, for: firstOfMonth) else { return [] }
        
        // Get weekday of first day (1 = Sunday, 2 = Monday, etc.)
        // We want Monday = 1, so adjust
        let firstWeekday = calendar.component(.weekday, from: firstOfMonth)
        let mondayBasedWeekday = firstWeekday == 1 ? 7 : firstWeekday - 1
        
        var allDays: [CalendarDay] = []
        let today = Date()
        let todayKey = Self.dayKeyFormatter.string(from: today)
        
        // Add empty days for padding (before first day of month)
        for _ in 1..<mondayBasedWeekday {
            allDays.append(CalendarDay(
                dayNumber: nil,
                isActivityDay: false,
                isCurrentStreak: false,
                isToday: false,
                isFuture: false
            ))
        }
        
        // Add actual days
        for day in range {
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: firstOfMonth) else { continue }
            let dayKey = Self.dayKeyFormatter.string(from: date)
            let isActivityDay = activityDays.contains(dayKey)
            let isCurrentStreak = currentStreakDays.contains(dayKey)
            let isToday = dayKey == todayKey
            let isFuture = date > today
            
            allDays.append(CalendarDay(
                dayNumber: day,
                isActivityDay: isActivityDay,
                isCurrentStreak: isCurrentStreak,
                isToday: isToday,
                isFuture: isFuture
            ))
        }
        
        // Split into rows of 7 days each
        var rows: [[CalendarDay]] = []
        var currentRow: [CalendarDay] = []
        
        for day in allDays {
            currentRow.append(day)
            if currentRow.count == 7 {
                rows.append(currentRow)
                currentRow = []
            }
        }
        
        // Add remaining days (last partial row)
        if !currentRow.isEmpty {
            while currentRow.count < 7 {
                currentRow.append(CalendarDay(
                    dayNumber: nil,
                    isActivityDay: false,
                    isCurrentStreak: false,
                    isToday: false,
                    isFuture: false
                ))
            }
            rows.append(currentRow)
        }
        
        return rows
    }
}

// MARK: - Calendar Day Model

struct CalendarDay: Identifiable {
    let id = UUID()
    let dayNumber: Int?
    /// True if user completed a habit on this day (any time in history)
    let isActivityDay: Bool
    /// True if this day is part of the current consecutive streak
    let isCurrentStreak: Bool
    let isToday: Bool
    let isFuture: Bool
}
