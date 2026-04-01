import Foundation
import Observation

extension HabitsViewModel {
    func setMainCardRewardProgressForPreview(
        currentValue: Int,
        goalValue: Int? = nil,
        cooldownUntil: Date? = nil
    ) {
        let resolvedGoalValue = goalValue ?? Self.mainCardRewardGoal
        mainCardRewardProgress = MainCardRewardProgress(
            currentValue: max(0, currentValue),
            goalValue: max(1, resolvedGoalValue),
            cooldownUntil: cooldownUntil
        )
    }

    func presentMainRewardRevealForPreview() {
        mainCardRewardProgress = MainCardRewardProgress(
            currentValue: Self.mainCardRewardGoal,
            goalValue: Self.mainCardRewardGoal,
            cooldownUntil: nil
        )
        mainRewardRevealQuote = RewardQuoteLibrary.nextQuote(excluding: unlockedRewardQuoteIDs)
            ?? RewardQuoteLibrary.random()
    }

    func collectMainRewardReveal() {
        guard let quote = mainRewardRevealQuote else { return }

        let now = Date.now
        applyRewardCardState(
            RewardCardProgressLogic.stateAfterCollect(
                cooldown: Self.mainCardRewardCooldown,
                at: now
            )
        )
        unlockedRewardQuoteIDs.insert(quote.id)
        mainRewardRevealQuote = nil
        cacheRewardCardStateIfPossible()
        rewardCardPersistenceService.cacheCurrentUserUnlockedQuote(quote, unlockedAt: now)

        Task {
            await rewardCardPersistenceService.persistCurrentUserUnlockedQuote(quote, unlockedAt: now)
            await persistRewardCardState()
        }
    }

    func dismissMainRewardReveal() {
        mainRewardRevealQuote = nil
        cacheRewardCardStateIfPossible()
        Task {
            await persistRewardCardState()
        }
    }

    func registerMainCardRewardCompletion(habitId _: UUID, completionDate: Date) {
        guard Calendar.current.isDateInToday(completionDate) else { return }

        let now = Date.now
        let normalizedState = RewardCardProgressLogic.normalizedState(
            currentRewardCardState(updatedAt: now),
            asOf: now,
            goalValue: Self.mainCardRewardGoal
        )
        applyRewardCardState(normalizedState)

        guard mainRewardRevealQuote == nil else { return }
        guard !mainCardRewardProgress.isOnCooldown(asOf: now) else { return }

        let transition = RewardCardProgressLogic.completionTransition(
            from: normalizedState,
            unlockedQuoteIDs: unlockedRewardQuoteIDs,
            now: now,
            increment: Self.mainCardRewardIncrement,
            goalValue: Self.mainCardRewardGoal,
            cooldown: Self.mainCardRewardCooldown
        )
        applyRewardCardState(transition.state)
        mainRewardRevealQuote = transition.revealQuote
        cacheRewardCardStateIfPossible()

        Task {
            await persistRewardCardState()
        }
    }

    func loadRewardCardPersistence() async {
        let snapshot = await currentUserRewardCardSnapshot()

        switch snapshot {
        case .loaded(let snapshot):
            applyRewardCardSnapshot(snapshot)
        case .noCurrentUser:
            resetRewardCardPersistenceState()
        }
    }

    private func currentUserRewardCardSnapshot() async -> RewardCardCurrentUserLoadResult {
        let snapshot = await rewardCardPersistenceService.loadCurrentUserRewardCardSnapshot()
        guard case .noCurrentUser = snapshot,
              authStore.session?.userId != nil else {
            return snapshot
        }

        // The first read after an account switch intentionally clears the previous user binding.
        // Retry once immediately so the new session can bootstrap without a timing workaround.
        return await rewardCardPersistenceService.loadCurrentUserRewardCardSnapshot()
    }

    func seedRewardCardProgressFromCacheIfAvailable() {
        guard case let .loaded(snapshot) = rewardCardPersistenceService.cachedCurrentUserRewardCardSnapshot() else {
            return
        }
        applyRewardCardSnapshot(snapshot)
    }

    private func persistRewardCardState() async {
        await rewardCardPersistenceService.persistCurrentUserRewardCardState(
            currentRewardCardState(updatedAt: Date.now)
        )
    }

    private func cacheRewardCardStateIfPossible() {
        rewardCardPersistenceService.cacheCurrentUserRewardCardState(
            currentRewardCardState(updatedAt: Date.now)
        )
    }

    func bindRewardCardPersistenceToAuthState() {
        withObservationTracking { [weak self] in
            guard let self else { return }
            _ = authStore.session?.userId
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                await self.loadRewardCardPersistence()
                self.bindRewardCardPersistenceToAuthState()
            }
        }
    }

    private func applyRewardCardSnapshot(_ snapshot: RewardCardCurrentUserSnapshot) {
        unlockedRewardQuoteIDs = Set(snapshot.unlockedQuotes.map(\.id))
        let baseState = snapshot.state ?? RewardCardProgressLogic.resetState(at: Date.now)
        let normalizedState = RewardCardProgressLogic.normalizedState(
            baseState,
            asOf: Date.now,
            goalValue: Self.mainCardRewardGoal
        )
        applyRewardCardState(normalizedState)
        mainRewardRevealQuote = RewardCardProgressLogic.revealQuote(
            for: normalizedState,
            unlockedQuoteIDs: unlockedRewardQuoteIDs,
            goalValue: Self.mainCardRewardGoal
        )
    }

    private func resetRewardCardPersistenceState() {
        unlockedRewardQuoteIDs = []
        mainRewardRevealQuote = nil
        applyRewardCardState(RewardCardProgressLogic.resetState(at: Date.now))
    }

    private func normalizeMainCardRewardProgress(asOf date: Date) {
        let currentState = currentRewardCardState(updatedAt: date)
        let normalizedState = RewardCardProgressLogic.normalizedState(
            currentState,
            asOf: date,
            goalValue: Self.mainCardRewardGoal
        )
        guard !hasEquivalentRewardCardState(lhs: currentState, rhs: normalizedState) else { return }

        applyRewardCardState(normalizedState)
        cacheRewardCardStateIfPossible()
        Task {
            await persistRewardCardState()
        }
    }

    private func currentRewardCardState(updatedAt: Date) -> RewardCardState {
        RewardCardState(
            progressValue: mainCardRewardProgress.currentValue,
            cooldownUntil: mainCardRewardProgress.cooldownUntil,
            pendingQuoteID: pendingRewardQuoteID,
            updatedAt: updatedAt
        )
    }

    private func applyRewardCardState(_ state: RewardCardState) {
        mainCardRewardProgress = MainCardRewardProgress(
            currentValue: min(max(0, state.progressValue), Self.mainCardRewardGoal),
            goalValue: Self.mainCardRewardGoal,
            cooldownUntil: state.cooldownUntil
        )
    }

    private func hasEquivalentRewardCardState(lhs: RewardCardState, rhs: RewardCardState) -> Bool {
        lhs.progressValue == rhs.progressValue &&
        lhs.cooldownUntil == rhs.cooldownUntil &&
        lhs.pendingQuoteID == rhs.pendingQuoteID
    }

    private var pendingRewardQuoteID: String? {
        mainRewardRevealQuote?.id
    }
}
