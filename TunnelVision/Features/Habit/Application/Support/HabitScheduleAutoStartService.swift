import Foundation

// MARK: - Protocol

public protocol HabitScheduleAutoStartServiceType: Sendable {
    func scheduleAutoStart(_ requests: [ScheduleAutoStartRequest]) async
    func markAsReset(habitId: UUID, dayKey: String)
    func clearResetMark(habitId: UUID, dayKey: String)
}

// MARK: - Data types

public struct ScheduleAutoStartRequest: Sendable {
    public let habitId: UUID
    public let dayKey: String
    public let startAt: Date
    
    public init(habitId: UUID, dayKey: String, startAt: Date) {
        self.habitId = habitId
        self.dayKey = dayKey
        self.startAt = startAt
    }
}

// MARK: - Implementation

/// Handles automatic starting of schedule habits when their time window begins.
/// Uses `ShieldRepository` to prevent auto-starting reset habits.
final class HabitScheduleAutoStartService: HabitScheduleAutoStartServiceType {
    private let habitRepository: HabitRepositoryProtocol
    private let shieldRepository: ShieldRepository
    private let buffer = ScheduleAutoActionBuffer()
    // Note: No more in-memory reset tracker! We use the centralized ShieldRepository
    // which is persisted in UserDefaults and shared across all components.

    init(habitRepository: HabitRepositoryProtocol, shieldRepository: ShieldRepository) {
        self.habitRepository = habitRepository
        self.shieldRepository = shieldRepository
    }

    func scheduleAutoStart(_ requests: [ScheduleAutoStartRequest]) async {
        guard !requests.isEmpty else { return }
        for req in requests {
            // Use the single, centralized reset tracker via ShieldRepository
            // This ensures consistency: if user resets a habit, ALL components see it
            let wasReset = shieldRepository.wasResetToday(habitId: req.habitId, dayKey: req.dayKey)
            
            if wasReset {
                #if DEBUG
                print("🚫 [AutoStart] Skipped (reset): habitId=\(req.habitId) dayKey=\(req.dayKey)")
                #endif
                continue
            }
            
            let key = "\(req.habitId.uuidString)|\(req.dayKey)"
            let allowed = await buffer.begin(key: key)
            guard allowed else { continue }
            do {
                #if DEBUG
                print("🚀 [AutoStart] Starting: habitId=\(req.habitId) dayKey=\(req.dayKey)")
                #endif
                try await persistStart(for: req)
            } catch {
                HabitLogger.debug("auto-start failed habitId=\(req.habitId) error=\(error)")
            }
            await buffer.finish(key: key)
        }
    }
    
    /// Mark a habit as reset by user - delegates to shieldRepository
    func markAsReset(habitId: UUID, dayKey: String) {
        shieldRepository.markAsReset(habitId: habitId, dayKey: dayKey)
    }
    
    /// Clear the reset mark - delegates to shieldRepository
    func clearResetMark(habitId: UUID, dayKey: String) {
        shieldRepository.clearReset(habitId: habitId, dayKey: dayKey)
    }

    // MARK: - Private

    private func persistStart(for request: ScheduleAutoStartRequest) async throws {
        let normalizedKey = DayKeyUtils.sanitize(request.dayKey)
        do {
            _ = try await habitRepository.createHabitOccurrence(
                habitId: request.habitId,
                dayKey: normalizedKey,
                startAt: request.startAt
            )
        } catch {
            // fallback to direct update/insertion
            let occId = try await habitRepository.fetchHabitOccurrenceId(habitId: request.habitId, dayKey: normalizedKey)
            if let existingId = occId {
                _ = try await habitRepository.updateHabitOccurrence(
                    id: existingId,
                    startAt: request.startAt,
                    endAt: nil
                )
            } else {
                _ = try await habitRepository.createHabitOccurrence(
                    habitId: request.habitId,
                    dayKey: normalizedKey,
                    startAt: request.startAt
                )
            }
        }
    }
}

// MARK: - Buffer actor

private actor ScheduleAutoActionBuffer {
    private var inFlight: Set<String> = []

    func begin(key: String) -> Bool {
        if inFlight.contains(key) { return false }
        inFlight.insert(key)
        return true
    }

    func finish(key: String) {
        inFlight.remove(key)
    }
}

// Note: ResetCooldownTracker was removed - now using centralized ShieldRepository
// This eliminates the "two trackers can get out of sync" problem.
