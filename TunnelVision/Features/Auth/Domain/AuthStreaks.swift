import Foundation

// MARK: - Models

/// Internal model for a day in the onboarding streak calendar.
struct AuthOnboardingWeekDay: Identifiable {
    let id = UUID()
    let date: Date
    let letter: String
    let number: Int
    let isToday: Bool
    let isFuture: Bool
}

// MARK: - Logic

/// Pure logic for calculating streaks and generating onboarding data.
struct AuthStreakCalculator {
    /// Calculates streak considering habit completions on "missed" app-open days.
    static func calculateStreak(
        today: String,
        lastActivityDate: String?,
        currentStreak: Int,
        gapActivityDates: Set<String>
    ) -> Int {
        if let lastDate = lastActivityDate, lastDate.isYesterday(relativeTo: today) {
            return currentStreak + 1
        }
        
        guard let lastDate = lastActivityDate else { return 1 }
        
        let daysBetween = lastDate.daysBetween(to: today)
        if daysBetween > 30 { return 1 }
        
        var consecutiveDays = currentStreak
        var checkDate = lastDate
        
        while true {
            guard let nextDate = checkDate.nextDayKey else { break }
            if nextDate == today {
                consecutiveDays += 1
                break
            }
            
            if gapActivityDates.contains(nextDate) {
                consecutiveDays += 1
                checkDate = nextDate
            } else {
                return calculateStreakFromCompletions(completedDates: gapActivityDates, today: today)
            }
        }
        
        return consecutiveDays
    }
    
    /// Calculates streak backwards from today based on completed habit dates.
    static func calculateStreakFromCompletions(completedDates: Set<String>, today: String) -> Int {
        var streak = 1
        var checkDate = today
        while let previousDate = checkDate.previousDayKey {
            if completedDates.contains(previousDate) {
                streak += 1
                checkDate = previousDate
            } else {
                break
            }
        }
        return streak
    }
    
    /// Generates a 7-day week for onboarding display.
    static func generateOnboardingWeek(relativeTo today: Date = Date(), calendar: Calendar = .current) -> [AuthOnboardingWeekDay] {
        let weekday = calendar.component(.weekday, from: today)
        let daysToMonday = (weekday == 1) ? 6 : (weekday - 2)
        guard let startOfWeek = calendar.date(byAdding: .day, value: -daysToMonday, to: today) else { return [] }
        
        let letters = ["S", "M", "T", "W", "T", "F", "S"]
        return (0..<7).compactMap { i in
            guard let date = calendar.date(byAdding: .day, value: i, to: startOfWeek) else { return nil }
            let dayNumber = calendar.component(.day, from: date)
            let weekdayIndex = calendar.component(.weekday, from: date)
            return AuthOnboardingWeekDay(
                date: date,
                letter: letters[weekdayIndex - 1],
                number: dayNumber,
                isToday: calendar.isDate(date, inSameDayAs: today),
                isFuture: date > today && !calendar.isDate(date, inSameDayAs: today)
            )
        }
    }
}

// MARK: - Service

/// Tracks consecutive days of activity (streak).
@MainActor
public final class AuthLoginStreakService: Sendable {
    private let habitRepository: HabitRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    
    public init(habitRepository: HabitRepositoryProtocol, profileRepository: ProfileRepositoryProtocol, sessionProvider: AuthSessionProviding) {
        self.habitRepository = habitRepository
        self.profileRepository = profileRepository
        self.sessionProvider = sessionProvider
    }

    @discardableResult
    func recordAppOpen() async throws -> Int {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let today = Date().toDayKey()
        let profile = try await profileRepository.fetchProfile(id: userId)
        
        if profile.stats.lastLoginDate == today {
            return profile.stats.loginStreak ?? 0
        }
        
        let newStreak: Int
        if let lastDate = profile.stats.lastLoginDate {
            let completedDates = await fetchCompletedHabitDates(userId: userId, fromDate: lastDate, toDate: today)
            newStreak = AuthStreakCalculator.calculateStreak(
                today: today,
                lastActivityDate: lastDate,
                currentStreak: profile.stats.loginStreak ?? 0,
                gapActivityDates: completedDates
            )
        } else {
            newStreak = 1
        }
        
        try await updateStats(profile: profile, newStreak: newStreak, today: today)
        return newStreak
    }

    @discardableResult
    func recalculateStreak() async throws -> Int {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let today = Date().toDayKey()
        guard let sixMonthsAgo = Calendar.current.date(byAdding: .month, value: -6, to: Date()) else { return 1 }
        
        let completedDates = await fetchCompletedHabitDates(userId: userId, fromDate: sixMonthsAgo.toDayKey(), toDate: today)
        var allActivityDates = completedDates
        allActivityDates.insert(today)
        
        var streak = 0
        var checkDate = today
        while allActivityDates.contains(checkDate) {
            streak += 1
            guard let previousDate = checkDate.previousDayKey else { break }
            checkDate = previousDate
        }
        
        let profile = try await profileRepository.fetchProfile(id: userId)
        try await updateStats(profile: profile, newStreak: streak, today: today)
        return streak
    }
    
    private func fetchCompletedHabitDates(userId: UUID, fromDate: String, toDate: String) async -> Set<String> {
        do {
            let completedDays = try await habitRepository.fetchHabitCompletions(userId: userId, upToDayKey: toDate).map(\.dayKey)
            return Set(completedDays.filter { $0 >= fromDate && $0 <= toDate })
        } catch {
            return []
        }
    }
    
    private func updateStats(profile: AppUser, newStreak: Int, today: String) async throws {
        let updatedStats = profile.stats.copy(withLoginStreak: newStreak, lastLoginDate: today)
        var updatedProfile = profile
        updatedProfile.stats = updatedStats
        _ = try await profileRepository.updateProfile(updatedProfile)
        
        if let currentLocalProfile = (sessionProvider as? AuthStore)?.userProfile {
            (sessionProvider as? AuthStore)?.update(profile: currentLocalProfile.updated(stats: updatedStats))
        }
    }
}
