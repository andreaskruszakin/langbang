import Foundation

// MARK: - TimerState

/// Canonical state for timer/schedule habits.
/// Derived from a single source of truth - no ad-hoc "if startAt == nil" logic elsewhere.
enum TimerState: Equatable, CustomStringConvertible {
    case ready                          // Not started, can be started
    case running(startedAt: Date, endsAt: Date?)  // Currently active
    case paused(elapsed: TimeInterval)  // Paused mid-session (future feature)
    case completed                      // Finished for the day
    case skipped                        // User skipped
    
    var description: String {
        switch self {
        case .ready: return "ready"
        case .running(let start, let end):
            let endStr = end.map { ISO8601DateFormatter().string(from: $0) } ?? "nil"
            return "running(started: \(ISO8601DateFormatter().string(from: start)), ends: \(endStr))"
        case .paused(let elapsed): return "paused(elapsed: \(elapsed)s)"
        case .completed: return "completed"
        case .skipped: return "skipped"
        }
    }
    
    var isActive: Bool {
        if case .running = self { return true }
        return false
    }
}

// MARK: - TimerStateResolver

/// Single source of truth for deriving timer/schedule state.
/// Use this everywhere instead of duplicating "if startAt == nil" logic.
enum TimerStateResolver {
    
    /// Resolves the canonical timer state from all inputs.
    /// - Parameters:
    ///   - instance: The habit instance from server/cache
    ///   - dayKey: Current day key (for reset tracker lookup)
    ///   - wasResetToday: Whether habit was reset locally (from HabitResetStateTracker)
    /// - Returns: The canonical TimerState
    static func resolve(
        instance: HabitInstance,
        dayKey: String,
        wasResetToday: Bool
    ) -> TimerState {
        
        // Build diagnostic context for logging
        let context = DiagnosticContext(
            habitId: instance.id,
            habitName: instance.name,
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
    
    /// Convenience overload that checks HabitResetStateTracker automatically
    static func resolve(instance: HabitInstance, dayKey: String) -> TimerState {
        let wasReset = HabitResetStateTracker.wasResetToday(habitId: instance.id, dayKey: dayKey)
        return resolve(instance: instance, dayKey: dayKey, wasResetToday: wasReset)
    }
    
    // MARK: - Private
    
    private static func deriveState(from ctx: DiagnosticContext) -> TimerState {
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
        
        // 5. Default: ready
        return .ready
    }
    
    // MARK: - Diagnostics
    
    private struct DiagnosticContext {
        let habitId: UUID
        let habitName: String
        let dayKey: String
        let serverStartAt: Date?
        let serverEndAt: Date?
        let serverHasBeenStarted: Bool
        let serverCompleted: Bool
        let serverSkipped: Bool
        let wasResetToday: Bool
    }
    
    private static func logTransition(context ctx: DiagnosticContext, resolvedState: TimerState) {
        // Only log interesting cases to avoid spam
        let isInteresting = ctx.wasResetToday || ctx.serverHasBeenStarted || resolvedState.isActive
        guard isInteresting else { return }
        
        print("""
        🔍 [TimerStateResolver] \(ctx.habitName)
           habitId: \(ctx.habitId)
           dayKey: \(ctx.dayKey)
           server: hasBeenStarted=\(ctx.serverHasBeenStarted), startAt=\(ctx.serverStartAt?.description ?? "nil"), completed=\(ctx.serverCompleted)
           local: wasResetToday=\(ctx.wasResetToday)
           → resolved: \(resolvedState)
        """)
    }
    
    private static func assertInvariants(context ctx: DiagnosticContext, state: TimerState) {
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
        
        // Invariant 3: completed → state should be .completed
        if ctx.serverCompleted && state != .completed {
            assertionFailure("""
            [TimerStateResolver] INVARIANT VIOLATED: server shows completed but state is \(state)
            Context: \(ctx)
            """)
        }
    }
}

// MARK: - TimerStateTransitionLogger

/// Logs state transitions for debugging async state issues.
/// Call this at every mutation point to track the exact source of state changes.
enum TimerStateTransitionLogger {
    
    enum TransitionSource: String {
        case detailVMStart = "DetailVM.start"
        case detailVMReset = "DetailVM.reset"
        case detailVMUndo = "DetailVM.undo"
        case detailVMComplete = "DetailVM.complete"
        case detailVMLoadProgress = "DetailVM.loadProgressSnapshot"
        case feedVMApply = "FeedVM.apply"
        case feedVMStart = "FeedVM.start"
        case autoStartService = "AutoStartService"
        case blockingService = "BlockingService"
        case realtimeUpdate = "RealtimeUpdate"
    }
    
    static func log(
        source: TransitionSource,
        habitId: UUID,
        habitName: String,
        dayKey: String,
        before: TimerState?,
        after: TimerState,
        additionalContext: [String: Any] = [:]
    ) {
        #if DEBUG
        let beforeStr = before?.description ?? "unknown"
        var contextStr = ""
        if !additionalContext.isEmpty {
            contextStr = "\n   context: \(additionalContext)"
        }
        
        print("""
        📝 [StateTransition] \(source.rawValue)
           habit: \(habitName) (\(habitId))
           dayKey: \(dayKey)
           transition: \(beforeStr) → \(after)\(contextStr)
        """)
        #endif
    }
}
