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
    var isCollectionLoading: Bool = false
    var rewardCollectionItems: [UnlockedRewardQuote] = []
    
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
    private let sessionProvider: any AuthSessionProviding
    private let rewardCardRepository: RewardCardRepositoryProtocol
    private var hasLoadedInitialData = false
    private var activityLoadTask: Task<Void, Never>?
    private var rewardCollectionTask: Task<Void, Never>?
    private var streakRecalculationTask: Task<Void, Never>?
    
    // Uses centralized AppFormatters.dayKey instead of local formatter
    
    // MARK: - Init
    
    init(
        streakCount: Int,
        queryService: HabitQueryServiceProtocol,
        loginStreakService: AuthLoginStreakServiceProtocol,
        sessionProvider: any AuthSessionProviding,
        rewardCardRepository: RewardCardRepositoryProtocol
    ) {
        self.streakCount = streakCount
        self.currentMonth = Date.now
        self.queryService = queryService
        self.loginStreakService = loginStreakService
        self.sessionProvider = sessionProvider
        self.rewardCardRepository = rewardCardRepository
        self.currentStreakDays = CalendarLogic.calculateCurrentStreakDays(streakCount: streakCount)
    }

    func loadIfNeeded() async {
        guard !hasLoadedInitialData else { return }
        hasLoadedInitialData = true
        loadActivityDays()
        recalculateStreakIfNeeded()
        loadRewardCollection()
    }
    
    /// Recalculates streak from habit completion history to fix incorrect counts.
    private func recalculateStreakIfNeeded() {
        streakRecalculationTask?.cancel()
        streakRecalculationTask = Task {
            do {
                let correctedStreak = try await loginStreakService.recalculateStreak()
                guard !Task.isCancelled else { return }
                if correctedStreak != self.streakCount {
                    #if DEBUG
                    print("🔄 [StreakDetailVM] Streak corrected: \(self.streakCount) → \(correctedStreak)")
                    #endif
                    self.streakCount = correctedStreak
                    self.currentStreakDays = CalendarLogic.calculateCurrentStreakDays(streakCount: correctedStreak)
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

    /// Loads the user's collected reward quotes for the streak sheet.
    func loadRewardCollection() {
        guard let userId = sessionProvider.getCurrentSession()?.userId else {
            rewardCollectionItems = []
            isCollectionLoading = false
            return
        }

        rewardCollectionTask?.cancel()
        isCollectionLoading = true

        rewardCollectionTask = Task {
            do {
                let items = try await rewardCardRepository.fetchUnlockedQuotes(userId: userId)
                    .sorted { lhs, rhs in
                        let leftDate = lhs.unlockedAt ?? .distantPast
                        let rightDate = rhs.unlockedAt ?? .distantPast
                        if leftDate == rightDate {
                            return lhs.quote.author < rhs.quote.author
                        }
                        return leftDate > rightDate
                    }

                guard !Task.isCancelled else { return }
                self.rewardCollectionItems = items
                self.isCollectionLoading = false
            } catch {
                guard !Task.isCancelled else { return }
                #if DEBUG
                print("⚠️ [StreakDetailVM] Failed to load reward collection: \(error)")
                #endif
                self.isCollectionLoading = false
            }
        }
    }
    
    // MARK: - Private Methods
    
    /// Load all activity days (days with completed habits) from the database
    private func loadActivityDays() {
        activityLoadTask?.cancel()
        isLoading = true
        
        activityLoadTask = Task {
            do {
                let days = try await fetchAllActivityDays()
                guard !Task.isCancelled else { return }
                // Merge with current streak days
                self.activityDays = days.union(self.currentStreakDays)
                self.isLoading = false
            } catch {
                guard !Task.isCancelled else { return }
                #if DEBUG
                print("⚠️ [StreakDetailVM] Failed to load activity days: \(error)")
                #endif
                // Keep last known activity days if available; otherwise fallback to current streak days.
                let fallback = self.activityDays.isEmpty
                    ? self.currentStreakDays
                    : self.activityDays.union(self.currentStreakDays)
                self.activityDays = fallback
                self.isLoading = false
            }
        }
    }
    
    /// Fetches all days where user completed at least one habit
    private func fetchAllActivityDays() async throws -> Set<String> {
        // Get date range: 6 months ago to today
        let calendar = Calendar.current
        let today = Date.now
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
