import Foundation

final class LimitsService: LimitsServiceProtocol {
    private let limitsRepository: LimitsRepositoryProtocol
    private let unlockRequestRepository: UnlockRequestRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

    init(
        limitsRepository: LimitsRepositoryProtocol,
        unlockRequestRepository: UnlockRequestRepositoryProtocol,
        profileRepository: ProfileRepositoryProtocol,
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.limitsRepository = limitsRepository
        self.unlockRequestRepository = unlockRequestRepository
        self.profileRepository = profileRepository
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
    }

    // MARK: - Limits

    func fetchAllLimits() async throws -> (dailyLimits: [DailyLimit], focusSchedules: [FocusSchedule], alwaysBlocked: [BlockedAppInfo]) {
        let userId = try requireUserId()
        async let limits = limitsRepository.fetchDailyLimits(userId: userId)
        async let schedules = limitsRepository.fetchFocusSchedules(userId: userId)
        async let blocked = limitsRepository.fetchAlwaysBlockedApps(userId: userId)
        return try await (limits, schedules, blocked)
    }

    func createDailyLimit(appName: String, appBundleId: String?, minutesPerDay: Int, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String]) async throws -> DailyLimit {
        let userId = try requireUserId()
        return try await limitsRepository.createDailyLimit(
            userId: userId, appName: appName, appBundleId: appBundleId,
            minutesPerDay: minutesPerDay, activeDays: activeDays,
            appTokens: appTokens, categoryTokens: categoryTokens
        )
    }

    func deleteDailyLimit(id: UUID) async throws {
        try await limitsRepository.deleteDailyLimit(id: id)
    }

    func createFocusSchedule(
        name: String, emoji: String,
        startHour: Int, startMinute: Int, endHour: Int, endMinute: Int,
        activeDays: Set<Weekday>, blockedApps: [(name: String, bundleId: String?, appTokens: [String], categoryTokens: [String])]
    ) async throws -> FocusSchedule {
        let userId = try requireUserId()
        return try await limitsRepository.createFocusSchedule(
            userId: userId, name: name, emoji: emoji,
            startHour: startHour, startMinute: startMinute,
            endHour: endHour, endMinute: endMinute,
            activeDays: activeDays, blockedApps: blockedApps
        )
    }

    func toggleFocusSchedule(id: UUID, isActive: Bool) async throws {
        try await limitsRepository.updateFocusScheduleActive(id: id, isActive: isActive)
    }

    func deleteFocusSchedule(id: UUID) async throws {
        try await limitsRepository.deleteFocusSchedule(id: id)
    }

    func addAlwaysBlockedApp(appName: String, appBundleId: String?, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String]) async throws -> BlockedAppInfo {
        let userId = try requireUserId()
        return try await limitsRepository.addAlwaysBlockedApp(
            userId: userId,
            appName: appName,
            appBundleId: appBundleId,
            activeDays: activeDays,
            appTokens: appTokens,
            categoryTokens: categoryTokens
        )
    }

    func removeAlwaysBlockedApp(id: UUID) async throws {
        try await limitsRepository.removeAlwaysBlockedApp(id: id)
    }

    // MARK: - Unlock Requests

    func fetchRequests() async throws -> (incoming: [UnlockRequest], outgoing: [UnlockRequest]) {
        let userId = try requireUserId()
        async let incomingRows = unlockRequestRepository.fetchIncomingRequests(approverId: userId)
        async let outgoingRows = unlockRequestRepository.fetchOutgoingRequests(requesterId: userId)

        let (incoming, outgoing) = try await (incomingRows, outgoingRows)

        let allSenderIds = Set(
            incoming.map(\.requesterId) + outgoing.map(\.approverId)
        )

        guard !allSenderIds.isEmpty else {
            return (incoming: [], outgoing: [])
        }

        let profiles = try await profileRepository.fetchProfiles(ids: Array(allSenderIds))
        let profilesById = Dictionary(uniqueKeysWithValues: profiles.map { ($0.id, $0) })

        let todayKey = Self.todayDayKey()

        let incomingRequests = await enrichRequests(
            incoming, direction: .incoming,
            senderKeyPath: \.requesterId, profilesById: profilesById, dayKey: todayKey
        )
        let outgoingRequests = await enrichRequests(
            outgoing, direction: .outgoing,
            senderKeyPath: \.approverId, profilesById: profilesById, dayKey: todayKey
        )

        return (incoming: incomingRequests, outgoing: outgoingRequests)
    }

    func sendUnlockRequest(
        to approverId: UUID,
        requestedApplicationToken: String?,
        requestedCategoryToken: String?,
        timeMinutes: Int,
        plea: String
    ) async throws -> RequestActionOutcome {
        let userId = try requireUserId()
        let row = try await unlockRequestRepository.createUnlockRequest(
            requesterId: userId,
            approverId: approverId,
            requestedApplicationToken: requestedApplicationToken,
            requestedCategoryToken: requestedCategoryToken,
            timeMinutes: timeMinutes,
            plea: plea
        )
        do {
            let delivery = try await unlockRequestRepository.sendNotification(requestId: row.id)
            if delivery.delivered {
                return .success
            }
            return .successWithWarning(
                delivery.message ?? "Request sent, but the notification may be delayed."
            )
        } catch {
            return .successWithWarning("Request sent, but the notification may be delayed.")
        }
    }

    func cancelRequest(id: UUID) async throws {
        try await unlockRequestRepository.deleteRequest(id: id)
    }

    func approveRequest(id: UUID, responseMessage: String?) async throws -> RequestActionOutcome {
        try await unlockRequestRepository.respondToRequest(id: id, status: "approved", responseMessage: responseMessage)
        do {
            let delivery = try await unlockRequestRepository.sendNotification(requestId: id)
            if delivery.delivered {
                return .success
            }
            return .successWithWarning(
                delivery.message ?? "Request approved, but the notification may be delayed."
            )
        } catch {
            return .successWithWarning("Request approved, but the notification may be delayed.")
        }
    }

    func denyRequest(id: UUID, responseMessage: String?) async throws -> RequestActionOutcome {
        try await unlockRequestRepository.respondToRequest(id: id, status: "denied", responseMessage: responseMessage)
        do {
            let delivery = try await unlockRequestRepository.sendNotification(requestId: id)
            if delivery.delivered {
                return .success
            }
            return .successWithWarning(
                delivery.message ?? "Request denied, but the notification may be delayed."
            )
        } catch {
            return .successWithWarning("Request denied, but the notification may be delayed.")
        }
    }

    // MARK: - Private

    private func requireUserId() throws -> UUID {
        guard let userId = sessionProvider.getCurrentSession()?.userId else {
            throw DomainError.notAuthenticated
        }
        return userId
    }

    private static func todayDayKey() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = .current
        return formatter.string(from: Date.now)
    }

    private func enrichRequests(
        _ rows: [UnlockRequestRow],
        direction: UnlockRequest.Direction,
        senderKeyPath: KeyPath<UnlockRequestRow, UUID>,
        profilesById: [UUID: AppUser],
        dayKey: String
    ) async -> [UnlockRequest] {
        var results: [UnlockRequest] = []

        for row in rows {
            let senderId = row[keyPath: senderKeyPath]
            let profile = profilesById[senderId]

            var senderHabits: [SenderHabit] = []
            if direction == .incoming {
                senderHabits = await fetchSenderHabits(userId: senderId, dayKey: dayKey)
            }

            let request = UnlockRequest(
                id: row.id,
                senderId: senderId.uuidString.lowercased(),
                senderName: profile?.displayName ?? profile?.username ?? "Unknown",
                senderUsername: profile.map { "@\($0.username)" } ?? "",
                senderAvatarURL: profile?.profileImageUrl,
                requestedApplicationToken: row.requestedApplicationToken,
                requestedCategoryToken: row.requestedCategoryToken,
                timeRequested: row.timeRequestedMinutes,
                plea: row.pleaMessage,
                responseMessage: row.responseMessage,
                date: row.createdAt,
                approvedAt: row.status != "pending" ? row.updatedAt : nil,
                direction: direction,
                status: UnlockRequest.Status(rawValue: row.status) ?? .pending,
                senderHabits: senderHabits
            )
            results.append(request)
        }

        return results
    }

    private func fetchSenderHabits(userId: UUID, dayKey: String) async -> [SenderHabit] {
        do {
            let habits = try await habitRepository.fetchHabits(userId: userId)
            // Use the non-actor view via limitsRepository to get public habit completions
            // (the actor view filters by auth.uid() and returns empty for other users)
            let completions = try await limitsRepository.fetchPublicHabitCompletions(
                userId: userId, dayKey: dayKey
            )

            // Only habits that have an occurrence for today are "today's habits"
            let todayHabitIds = Set(completions.map(\.habitId))
            let completedHabitIds = Set(
                completions.filter(\.completed).map(\.habitId)
            )
            let habitsById = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, $0) })

            return todayHabitIds.compactMap { habitId in
                guard let habit = habitsById[habitId] else { return nil }
                return SenderHabit(
                    id: habit.id,
                    emoji: habit.emoji,
                    name: habit.title,
                    subtitle: habit.habitType.rawValue.capitalized,
                    isCompleted: completedHabitIds.contains(habit.id)
                )
            }
        } catch {
            return []
        }
    }
}
