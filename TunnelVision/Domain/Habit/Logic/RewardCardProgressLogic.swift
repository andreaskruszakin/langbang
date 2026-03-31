import Foundation

public struct RewardCardProgressTransition: Equatable, Sendable {
    public let state: RewardCardState
    public let revealQuote: RewardQuote?

    public init(state: RewardCardState, revealQuote: RewardQuote?) {
        self.state = state
        self.revealQuote = revealQuote
    }
}

public enum RewardCardProgressLogic {
    public static let defaultGoalValue = 20
    public static let defaultIncrement = 5
    public static let defaultCooldown: TimeInterval = 8 * 60 * 60

    public static func resetState(at date: Date) -> RewardCardState {
        RewardCardState(
            progressValue: 0,
            cooldownUntil: nil,
            pendingQuoteID: nil,
            updatedAt: date
        )
    }

    public static func normalizedState(
        _ state: RewardCardState,
        asOf date: Date,
        goalValue: Int = defaultGoalValue
    ) -> RewardCardState {
        let clampedProgress = min(max(0, state.progressValue), goalValue)
        if let cooldownUntil = state.cooldownUntil, cooldownUntil <= date {
            return resetState(at: date)
        }

        guard clampedProgress != state.progressValue else { return state }

        return RewardCardState(
            progressValue: clampedProgress,
            cooldownUntil: state.cooldownUntil,
            pendingQuoteID: state.pendingQuoteID,
            updatedAt: date
        )
    }

    public static func completionTransition(
        from state: RewardCardState,
        unlockedQuoteIDs: Set<String>,
        now: Date,
        increment: Int = defaultIncrement,
        goalValue: Int = defaultGoalValue,
        cooldown: TimeInterval = defaultCooldown
    ) -> RewardCardProgressTransition {
        let normalizedState = normalizedState(state, asOf: now, goalValue: goalValue)

        let shouldFastTrackFirstUnlock =
            normalizedState.progressValue == 0 &&
            normalizedState.cooldownUntil == nil &&
            normalizedState.pendingQuoteID == nil &&
            unlockedQuoteIDs.isEmpty

        let nextValue = shouldFastTrackFirstUnlock
            ? goalValue
            : normalizedState.progressValue + increment
        let resolvedProgress = min(goalValue, max(0, nextValue))

        if resolvedProgress >= goalValue {
            if let nextQuote = RewardQuoteLibrary.nextQuote(excluding: unlockedQuoteIDs) {
                return RewardCardProgressTransition(
                    state: RewardCardState(
                        progressValue: goalValue,
                        cooldownUntil: nil,
                        pendingQuoteID: nextQuote.id,
                        updatedAt: now
                    ),
                    revealQuote: nextQuote
                )
            }

            return RewardCardProgressTransition(
                state: RewardCardState(
                    progressValue: 0,
                    cooldownUntil: now.addingTimeInterval(cooldown),
                    pendingQuoteID: nil,
                    updatedAt: now
                ),
                revealQuote: nil
            )
        }

        return RewardCardProgressTransition(
            state: RewardCardState(
                progressValue: resolvedProgress,
                cooldownUntil: nil,
                pendingQuoteID: nil,
                updatedAt: now
            ),
            revealQuote: nil
        )
    }

    public static func stateAfterCollect(
        cooldown: TimeInterval = defaultCooldown,
        at date: Date
    ) -> RewardCardState {
        RewardCardState(
            progressValue: 0,
            cooldownUntil: date.addingTimeInterval(cooldown),
            pendingQuoteID: nil,
            updatedAt: date
        )
    }

    public static func revealQuote(
        for state: RewardCardState,
        unlockedQuoteIDs: Set<String>,
        goalValue: Int = defaultGoalValue
    ) -> RewardQuote? {
        guard state.cooldownUntil == nil, state.progressValue >= goalValue else {
            return nil
        }

        if let pendingQuoteID = state.pendingQuoteID {
            return RewardQuoteLibrary.quote(id: pendingQuoteID)
        }

        return RewardQuoteLibrary.nextQuote(excluding: unlockedQuoteIDs)
    }
}
