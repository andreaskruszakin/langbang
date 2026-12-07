import Foundation

// MARK: - TimerState

/// Canonical state for timer/schedule habits.
/// Derived from a single source of truth - no ad-hoc "if startAt == nil" logic elsewhere.
public enum TimerState: Equatable, CustomStringConvertible {
    case ready                          // Not started, can be started
    case running(startedAt: Date, endsAt: Date?)  // Currently active
    case paused(elapsed: TimeInterval)  // Paused mid-session
    case completed                      // Finished for the day
    case skipped                        // User skipped
    
    public var description: String {
        switch self {
        case .ready: return "ready"
        case .running(let start, let end):
            let endStr = end.map { DomainDateUtils.iso8601String(for: $0) } ?? "nil"
            return "running(started: \(DomainDateUtils.iso8601String(for: start)), ends: \(endStr))"
        case .paused(let elapsed): return "paused(elapsed: \(elapsed)s)"
        case .completed: return "completed"
        case .skipped: return "skipped"
        }
    }
    
    public var isActive: Bool {
        if case .running = self { return true }
        return false
    }
}

// MARK: - TimerStateResolver

/// Single source of truth for deriving timer/schedule state.
/// Use this everywhere instead of duplicating "if startAt == nil" logic.
public struct TimerStateResolver {
    public init(shieldRepository: ShieldRepositoryProtocol) {
        _ = shieldRepository
    }
    
    /// Resolves the canonical timer state from all inputs.
    /// - Parameters:
    ///   - instance: The habit instance from server/cache
    ///   - dayKey: Current day key (for reset tracker lookup)
    ///   - wasResetToday: Whether habit was reset locally (from ShieldRepositoryProtocol)
    /// - Returns: The canonical TimerState
    public func resolve(
        instance: HabitInstance,
        dayKey: String,
        wasResetToday: Bool
    ) -> TimerState {
        
        // Build diagnostic context for logging
        let context = DiagnosticContext(
            habitId: instance.id,
            habitName: instance.name,
            type: instance.type,
            dayKey: dayKey,
            serverStartAt: instance.startAt,
            serverEndAt: instance.endAt,
            serverHasBeenStarted: instance.hasBeenStarted,
            serverCompleted: instance.completed,
            serverSkipped: instance.skipped,
            wasResetToday: wasResetToday
        )
        
        let state = deriveState(from: context)
        
        #if DEBUG
        logTransition(context: context, resolvedState: state)
        assertInvariants(context: context, state: state)
        #endif
        
        return state
    }
    
    // MARK: - Private
    
    private func deriveState(from ctx: DiagnosticContext) -> TimerState {
        // Priority order matters:
        // 1. Skipped overrides everything
        if ctx.serverSkipped {
            return .skipped
        }
        
        // 2. Completed overrides running
        if ctx.serverCompleted {
            return .completed
        }
        
        // 3. Reset overrides stale "started" data from server
        if ctx.wasResetToday && ctx.serverHasBeenStarted {
            // Server shows started, but we reset locally - treat as ready
            return .ready
        }
        
        // 4. Running if started
        if ctx.serverHasBeenStarted, let startAt = ctx.serverStartAt {
            return .running(startedAt: startAt, endsAt: ctx.serverEndAt)
        }
        
        // 5. Schedule habits are active during their time window
        if isScheduleWindowActive(ctx, now: Date.now) {
            return .running(startedAt: ctx.serverStartAt!, endsAt: ctx.serverEndAt)
        }

        // 6. Default: ready
        return .ready
    }
    
    // MARK: - Diagnostics
    
    private struct DiagnosticContext {
        let habitId: UUID
        let habitName: String
        let type: HabitType
        let dayKey: String
        let serverStartAt: Date?
        let serverEndAt: Date?
        let serverHasBeenStarted: Bool
        let serverCompleted: Bool
        let serverSkipped: Bool
        let wasResetToday: Bool
    }

    private func isScheduleWindowActive(_ ctx: DiagnosticContext, now: Date) -> Bool {
        guard ctx.type == .schedule else { return false }
        guard !ctx.wasResetToday else { return false }
        guard let startAt = ctx.serverStartAt, let rawEndAt = ctx.serverEndAt else { return false }

        var endAt = rawEndAt
        if endAt <= startAt {
            endAt = endAt.addingTimeInterval(24 * 60 * 60)
        }

        return now >= startAt && now < endAt
    }
    
    private func logTransition(context ctx: DiagnosticContext, resolvedState: TimerState) {
        // Only log interesting cases to avoid spam
        let isInteresting = ctx.wasResetToday || ctx.serverHasBeenStarted || resolvedState.isActive
        guard isInteresting else { return }
        
        print("""
        🔍 [TimerStateResolver] \(ctx.habitName)
           habitId: \(ctx.habitId)
           type: \(ctx.type.rawValue)
           dayKey: \(ctx.dayKey)
           server: hasBeenStarted=\(ctx.serverHasBeenStarted), startAt=\(ctx.serverStartAt?.description ?? "nil"), completed=\(ctx.serverCompleted)
           local: wasResetToday=\(ctx.wasResetToday)
           → resolved: \(resolvedState)
        """)
    }
    
    private func assertInvariants(context ctx: DiagnosticContext, state: TimerState) {
        // Invariant 1: startAt == nil → cannot be running
        if ctx.serverStartAt == nil && state.isActive {
            assertionFailure("""
            [TimerStateResolver] INVARIANT VIOLATED: startAt is nil but state is running
            Context: \(ctx)
            """)
        }
        
        // Invariant 2: wasResetToday + serverStarted → should NOT be running (override applied)
        if ctx.wasResetToday && ctx.serverHasBeenStarted && state.isActive {
            assertionFailure("""
            [TimerStateResolver] INVARIANT VIOLATED: habit was reset but still showing as running
            Context: \(ctx)
            """)
        }
        
        // Invariant 3: completed → state should be .completed, unless skipped, which wins (rule 1)
        if ctx.serverCompleted && !ctx.serverSkipped && state != .completed {
            assertionFailure("""
            [TimerStateResolver] INVARIANT VIOLATED: server shows completed but state is \(state)
            Context: \(ctx)
            """)
        }
    }
}
