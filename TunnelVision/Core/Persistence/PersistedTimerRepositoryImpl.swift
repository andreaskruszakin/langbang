import Foundation

final class PersistedTimerRepositoryImpl: PersistedTimerRepository {
    private let store = ShieldContextStore.shared
    
    func save(_ timer: PersistedTimer) {
        let internalTimer = ShieldContextStore.PersistedTimer(
            habitId: timer.habitId,
            habitName: timer.habitName,
            habitEmoji: timer.habitEmoji,
            startAt: timer.startAt,
            durationSeconds: timer.durationSeconds,
            appTokens: timer.appTokens,
            categoryTokens: timer.categoryTokens
        )
        store.saveActiveTimer(internalTimer)
    }
    
    func remove(habitId: UUID) {
        store.removeActiveTimer(habitId: habitId)
    }
    
    func getActiveTimers() -> [PersistedTimer] {
        return store.getActiveTimers().map { internalTimer in
            PersistedTimer(
                habitId: internalTimer.habitId,
                habitName: internalTimer.habitName,
                habitEmoji: internalTimer.habitEmoji,
                startAt: internalTimer.startAt,
                durationSeconds: internalTimer.durationSeconds,
                appTokens: internalTimer.appTokens,
                categoryTokens: internalTimer.categoryTokens
            )
        }
    }
    
    func getValidActiveTimers() -> [PersistedTimer] {
        return store.getValidActiveTimers().map { internalTimer in
            PersistedTimer(
                habitId: internalTimer.habitId,
                habitName: internalTimer.habitName,
                habitEmoji: internalTimer.habitEmoji,
                startAt: internalTimer.startAt,
                durationSeconds: internalTimer.durationSeconds,
                appTokens: internalTimer.appTokens,
                categoryTokens: internalTimer.categoryTokens
            )
        }
    }
    
    func clearAll() {
        store.clearAllActiveTimers()
    }
}
