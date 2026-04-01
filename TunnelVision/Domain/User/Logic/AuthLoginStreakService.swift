import Foundation

/// Implementation of the login streak service.
public final class AuthLoginStreakService: AuthLoginStreakServiceProtocol {
    private let habitRepository: HabitRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    
    public init(
        habitRepository: HabitRepositoryProtocol,
        profileRepository: ProfileRepositoryProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.habitRepository = habitRepository
        self.profileRepository = profileRepository
        self.sessionProvider = sessionProvider
    }

    @discardableResult
    public func recordAppOpen() async throws -> Int {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { throw DomainError.notAuthenticated }
        let today = DomainDateUtils.dayKey(for: Date.now)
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
    public func recalculateStreak() async throws -> Int {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { throw DomainError.notAuthenticated }
        let today = DomainDateUtils.dayKey(for: Date.now)
        guard let sixMonthsAgo = Calendar.current.date(byAdding: .month, value: -6, to: Date.now) else { return 1 }
        
        let completedDates = await fetchCompletedHabitDates(
            userId: userId,
            fromDate: DomainDateUtils.dayKey(for: sixMonthsAgo),
            toDate: today
        )
        var allActivityDates = completedDates
        allActivityDates.insert(today)
        
        var streak = 0
        var checkDate = today
        while allActivityDates.contains(checkDate) {
            streak += 1
            guard let previousDate = DomainDayKeyUtils.previousDayKey(checkDate) else { break }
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
        
        let finalizedProfile = updatedProfile
        // Post notification so the App Layer (AuthStore) can update its local profile state
        // This avoids a circular dependency or illegal layer cast.
        await MainActor.run {
            NotificationCenter.default.post(
                name: .authProfileUpdated,
                object: finalizedProfile
            )
        }
    }
}
