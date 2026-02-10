import Foundation

private enum BuddyProgressSnapshotCache {
    static var storage: [String: [UUID: Set<String>]] = [:]
}

@MainActor
extension HabitDetailViewModel {
    var shouldShowBuddyUpCard: Bool {
        buddyUpDisplay != nil
    }

    var buddyUpDisplay: HabitBuddyUpDisplay? {
        guard let viewerId = habitFacade.account.auth.session?.userId else { return nil }
        let friends = uniqueFriends.filter { $0.id != viewerId }
        guard friends.isEmpty == false else { return nil }

        let weekDays = weekDayKeys(for: date)
        let highlightIndex = weekdayIndex(for: date)
        let weekdays = ["M", "T", "W", "T", "F", "S", "S"]

        let currentUserCompletions = buddyWeekCompletions[viewerId] ?? []
        var rows: [HabitBuddyUpRowDisplay] = [
            HabitBuddyUpRowDisplay(
                id: viewerId,
                name: "You",
                avatarText: userAvatarText,
                avatarURL: habitFacade.account.auth.userProfile?.profileImageUrl.flatMap(URL.init(string:)),
                isCurrentUser: true,
                dayStates: dayStates(
                    weekDayKeys: weekDays,
                    completedDayKeys: currentUserCompletions,
                    highlightIndex: highlightIndex
                )
            )
        ]

        if let friend = friends.first {
            let friendCompletions = buddyWeekCompletions[friend.id] ?? []
            rows.append(
                HabitBuddyUpRowDisplay(
                    id: friend.id,
                    name: friend.name,
                    avatarText: initials(for: friend.name),
                    avatarURL: friend.avatarURL,
                    isCurrentUser: false,
                    dayStates: dayStates(
                        weekDayKeys: weekDays,
                        completedDayKeys: friendCompletions,
                        highlightIndex: highlightIndex
                    )
                )
            )
        }

        let completedCount = rows.reduce(0) { total, row in
            total + row.dayStates.filter { $0 == .completed }.count
        }
        let totalSlots = rows.count * 7
        let headline: String? = totalSlots > 0
            ? "\(completedCount)/\(totalSlots) this week"
            : nil

        return HabitBuddyUpDisplay(
            title: "Buddy up",
            headline: headline,
            weekdaySymbols: weekdays,
            highlightIndex: highlightIndex,
            rows: rows,
            summary: "Complete today to keep your shared streak moving."
        )
    }

    func refreshBuddyProgressSnapshot() async {
        guard let viewerId = habitFacade.account.auth.session?.userId else { return }
        let friends = uniqueFriends.filter { $0.id != viewerId }
        guard friends.isEmpty == false else {
            buddyWeekCompletions = [:]
            BuddyProgressSnapshotCache.storage.removeValue(forKey: buddyWeekCacheKey)
            return
        }

        let weekDays = weekDayKeys(for: date)
        guard let fromDayKey = weekDays.first, let toDayKey = weekDays.last else { return }

        do {
            let rows = try await habitFacade.data.repository.fetchHabitBuddyProgress(
                habitId: habitId,
                fromDayKey: fromDayKey,
                toDayKey: toDayKey
            )

            var completions: [UUID: Set<String>] = [:]
            completions[viewerId] = []
            if let friend = friends.first {
                completions[friend.id] = []
            }

            for row in rows where row.completed {
                completions[row.userId, default: []].insert(row.dayKey)
            }
            buddyWeekCompletions = completions
            BuddyProgressSnapshotCache.storage[buddyWeekCacheKey] = completions
        } catch {
            // Keep existing snapshot to avoid UI flicker on transient failures.
        }
    }

    func hydrateBuddyProgressFromCacheIfAvailable() {
        guard let viewerId = habitFacade.account.auth.session?.userId else { return }
        let friends = uniqueFriends.filter { $0.id != viewerId }
        guard friends.isEmpty == false else { return }
        guard let cached = BuddyProgressSnapshotCache.storage[buddyWeekCacheKey] else { return }
        buddyWeekCompletions = cached
    }

    func startBuddyProgressPolling() {
        buddyPollingTask?.cancel()
        guard shouldShowBuddyUpCard else { return }

        buddyPollingTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                await self.refreshBuddyProgressSnapshot()
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
        }
    }

    func stopBuddyProgressPolling() {
        buddyPollingTask?.cancel()
        buddyPollingTask = nil
    }

    private var uniqueFriends: [HabitFriend] {
        let source = currentInstance?.friends ?? initialData?.instance?.friends ?? []
        var seen = Set<UUID>()
        return source.filter { friend in
            seen.insert(friend.id).inserted
        }
    }

    private var userAvatarText: String {
        let trimmed = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty == false {
            return trimmed
        }
        return initials(for: title)
    }

    private func initials(for name: String) -> String {
        let words = name
            .split(separator: " ")
            .map { String($0) }
            .filter { $0.isEmpty == false }
        if words.isEmpty { return "?" }
        if words.count == 1 {
            return String(words[0].prefix(1)).uppercased()
        }
        let first = words[0].prefix(1)
        let second = words[1].prefix(1)
        return "\(first)\(second)".uppercased()
    }

    private func weekdayIndex(for date: Date) -> Int {
        let rawWeekday = Calendar.current.component(.weekday, from: date)
        return (rawWeekday + 5) % 7
    }

    private func weekDayKeys(for date: Date) -> [String] {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        let start = calendar.date(
            from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        ) ?? date

        return (0..<7).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            return DayKeyUtils.dayKey(day)
        }
    }

    private func dayStates(
        weekDayKeys: [String],
        completedDayKeys: Set<String>,
        highlightIndex: Int
    ) -> [HabitBuddyDayState] {
        let todayKey = DayKeyUtils.dayKey(date)
        return weekDayKeys.enumerated().map { index, dayKey in
            if completedDayKeys.contains(dayKey) {
                return .completed
            }
            if index == highlightIndex && dayKey == todayKey {
                return .pending
            }
            return .empty
        }
    }

    private var buddyWeekCacheKey: String {
        let weekStart = weekDayKeys(for: date).first ?? DayKeyUtils.dayKey(date)
        return "\(habitId.uuidString)|\(weekStart)"
    }

    func inviteBuddy(_ friend: HabitFriend) async {
        guard !isMutating else { return }
        isMutating = true
        defer { isMutating = false }

        do {
            try await habitFacade.data.repository.createHabitBuddyInvite(
                habitId: habitId,
                inviteeUserId: friend.id
            )
            errorMessage = nil
        } catch {
            errorMessage = "Couldn’t send buddy invite. Please try again."
        }
    }

    func leaveBuddy() async {
        guard canLeaveBuddy else { return }
        guard !isMutating else { return }
        isMutating = true
        defer { isMutating = false }

        do {
            try await habitFacade.data.repository.deleteHabitBuddy(habitId: habitId)
            buddyWeekCompletions = [:]
            BuddyProgressSnapshotCache.storage.removeValue(forKey: buddyWeekCacheKey)

            if var instance = currentInstance {
                instance.friends = []
                currentInstance = instance
            }

            errorMessage = nil
            NotificationCenter.default.post(name: .habitDeleted, object: habitId)
        } catch {
            errorMessage = "Couldn’t leave buddy habit. Please try again."
        }
    }
}
