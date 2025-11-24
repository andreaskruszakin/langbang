import Foundation
import SwiftUI

@MainActor
final class HabitDetailViewModel: ObservableObject {
    enum HabitKind { case schedule, timer, track }

    struct PeerUI: Identifiable { let id: UUID; let username: String; let avatarURL: String? }
    struct PostTileUI: Identifiable { let id: UUID; let backURL: String; let frontURL: String? }

    // Inputs
    let habitId: UUID
    let kind: HabitKind

    // Outputs
    @Published var title: String = ""
    @Published var emoji: String = ""
    @Published var countdownText: String = ""
    @Published var progressFraction: Double = 0
    @Published var windowStart: String = ""
    @Published var windowEnd: String = ""
    @Published var peers: [PeerUI] = []
    @Published var posts: [PostTileUI] = []
    @Published var isActive: Bool = false
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var recurrenceDays: Set<Int> = Set(1...7)

    private var tickTask: Task<Void, Never>? = nil
    private let supabase = SupabaseManager.shared
    private let date: Date
    private let feedService: HabitsFeedService
    private var currentInstance: HabitInstance?
    private var scheduleFromTime: String?
    private var scheduleToTime: String?
    private var trackGoalUnitValue: String = HabitUnit.times.rawValue
    private var trackGoalValue: Int = 0

    init(habitId: UUID, kind: HabitKind, date: Date, feedService: HabitsFeedService = SupabaseHabitsFeedService()) {
        self.habitId = habitId
        self.kind = kind
        self.date = date
        self.feedService = feedService
    }

    deinit { tickTask?.cancel() }

    func onAppear() {
        refreshAll()
        startTicking()
    }

    func refreshAll() {
        Task {
            isLoading = true
            defer { isLoading = false }
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await self.loadHabitMeta() }
                group.addTask { await self.loadTodayPosts() }
                group.addTask { await self.loadPeers() }
                group.addTask { await self.loadProgressSnapshot() }
            }
            self.refreshProgressUI(now: Date())
        }
    }

    private func startTicking() {
        tickTask?.cancel()
        tickTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                while !Task.isCancelled {
                    try await Task.sleep(nanoseconds: 1_000_000_000)
                    self.updateCountdown(now: Date())
                }
            } catch {
                // Ignore cancellation errors
            }
        }
    }

    // MARK: - Loads
    private func loadHabitMeta() async {
        do {
            let res = try await supabase.client
                .from("habits")
                .select("title,emoji")
                .eq("id", value: habitId.uuidString)
                .single()
                .execute()
            if let dict = try JSONSerialization.jsonObject(with: res.data) as? [String: Any] {
                await MainActor.run {
                    self.title = (dict["title"] as? String) ?? "Habit"
                    self.emoji = (dict["emoji"] as? String) ?? ""
                }
            }

            if case .schedule = kind {
                let sres = try await supabase.client
                    .from("habit_schedule")
                    .select("from_time,to_time")
                    .eq("habit_id", value: habitId.uuidString)
                    .single()
                    .execute()
                if let dict = try JSONSerialization.jsonObject(with: sres.data) as? [String: Any],
                   let from = dict["from_time"] as? String, let to = dict["to_time"] as? String {
                    await MainActor.run {
                    self.scheduleFromTime = from
                    self.scheduleToTime = to
                        self.windowStart = Self.hm(from)
                        self.windowEnd = Self.hm(to)
                        self.updateCountdown(now: Date(), fromTime: from, toTime: to)
                    }
                }
            } else if case .track = kind {
                await loadTrackGoal()
            }
            await loadRecurrenceDays()
        } catch { await MainActor.run { self.errorMessage = error.localizedDescription } }
    }

    private func loadTodayPosts() async {
        guard let currentId = supabase.currentUser?.id else { return }
        do {
            // Build set: current user + friends
            let friends = try? await supabase.friendsService.fetchFriends()
            var userIds: [UUID] = [currentId]
            if let friends = friends {
                userIds.append(contentsOf: friends.compactMap { UUID(uuidString: $0.id) })
            }
            let posts = try await supabase.postsService.fetchTodaysPostsForUsers(visionId: habitId, userIds: userIds)
            let mapped: [PostTileUI] = posts.compactMap { m in
                guard let id = m.id else { return nil }
                return PostTileUI(id: id, backURL: m.image_url_back, frontURL: m.image_url_front)
            }
            await MainActor.run { self.posts = mapped }
        } catch { await MainActor.run { self.posts = [] } }
    }

    private func loadPeers() async {
        do {
            // Load friends
            let friends = try await supabase.friendsService.fetchFriends()
            let friendIdStrs = friends.map { $0.id }

            // If we have a title/emoji, fetch their habits and filter by match; otherwise, fall back to just friends list
            if !title.isEmpty || !emoji.isEmpty {
                guard !friendIdStrs.isEmpty else {
                    await MainActor.run { self.peers = [] }
                    return
                }
                let res = try await supabase.client
                    .from("habits")
                    .select("user_id,title,emoji")
                    .in("user_id", values: friendIdStrs)
                    .execute()
                var matchedIds: Set<String> = []
                if let arr = try? JSONSerialization.jsonObject(with: res.data) as? [[String: Any]] {
                    let myTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    let myEmoji = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
                    for r in arr {
                        guard let uid = r["user_id"] as? String else { continue }
                        let t = (r["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        let e = (r["emoji"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                        if (t != nil && t == myTitle) || (e != nil && e == myEmoji) { matchedIds.insert(uid) }
                    }
                }
                let peers = friends.filter { matchedIds.contains($0.id) }
                let mapped = peers.prefix(6).map { PeerUI(id: UUID(uuidString: $0.id) ?? UUID(), username: $0.username, avatarURL: $0.profile_image_url) }
                await MainActor.run { self.peers = mapped }
            } else {
                let mapped = friends.prefix(6).map { PeerUI(id: UUID(uuidString: $0.id) ?? UUID(), username: $0.username, avatarURL: $0.profile_image_url) }
                await MainActor.run { self.peers = mapped }
            }
        } catch {
            await MainActor.run { self.peers = [] }
        }
    }

    // MARK: - Countdown / Progress
    private func updateCountdown(now: Date, fromTime: String? = nil, toTime: String? = nil) {
        switch kind {
        case .schedule:
            scheduleCountdown(now: now, fromTime: fromTime ?? scheduleFromTime, toTime: toTime ?? scheduleToTime)
        case .timer, .track:
            refreshProgressUI(now: now)
        }
    }

    private func scheduleCountdown(now: Date, fromTime: String?, toTime: String?) {
        guard let f = fromTime, let t = toTime else { return }
        // Build today’s dates for from/to (assumes same-day or overnight window)
        let cal = Calendar(identifier: .gregorian)
        let components = cal.dateComponents([.year,.month,.day], from: now)
        func date(_ hm: String, dayOffset: Int) -> Date? {
            let parts = hm.split(separator: ":"); guard parts.count >= 2 else { return nil }
            var c = DateComponents(); c.year = components.year; c.month = components.month; c.day = (components.day ?? 0) + dayOffset
            c.hour = Int(parts[0]); c.minute = Int(parts[1]); return cal.date(from: c)
        }
        guard let start = date(f, dayOffset: 0) else { return }
        let endSameDay = date(t, dayOffset: 0)
        let endNextDay = date(t, dayOffset: 1)
        let end = (endSameDay ?? now) <= start ? (endNextDay ?? now) : (endSameDay ?? now)

        if now < start { // not started yet
            let diff = Int(start.timeIntervalSince(now))
            countdownText = "Starting in " + Self.hms(diff)
            isActive = false
            progressFraction = 0
        } else if now <= end { // in window
            let diff = Int(end.timeIntervalSince(now))
            countdownText = "Ends in " + Self.hms(diff)
            isActive = true
            let total = end.timeIntervalSince(start)
            let elapsed = now.timeIntervalSince(start)
            progressFraction = max(0, min(1, elapsed / total))
        } else { // passed; next start tomorrow
            countdownText = "Starting soon"
            isActive = false
            progressFraction = 0
        }
    }

    private func refreshProgressUI(now: Date) {
        switch kind {
        case .schedule:
            scheduleCountdown(now: now, fromTime: scheduleFromTime, toTime: scheduleToTime)
        case .timer:
            guard let instance = currentInstance,
                  case .time(let total, _) = instance.progress,
                  total > 0 else {
                countdownText = "Ready"
                progressFraction = 0
                return
            }
            let start = instance.startAt ?? now
            let elapsed = max(0, now.timeIntervalSince(start))
            let clampedElapsed = min(elapsed, total)
            let remaining = max(0, total - clampedElapsed)
            progressFraction = clampedElapsed / total
            windowStart = Self.prettyDuration(seconds: clampedElapsed)
            windowEnd = Self.prettyDuration(seconds: total)
            countdownText = remaining > 0 ? "Ends in \(Self.hms(Int(remaining)))" : "Completed"
        case .track:
            guard let instance = currentInstance,
                  case .reps(let done, let total) = instance.progress else {
                countdownText = "Today"
                progressFraction = 0
                return
            }
            let goal = max(total, trackGoalValue)
            let denominator = max(1, goal)
            let clampedDone = max(0, min(done, denominator))
            progressFraction = Double(clampedDone) / Double(denominator)
            let unit = trackGoalUnitValue
            windowStart = "\(clampedDone) \(unit)"
            windowEnd = "\(denominator) \(unit)"
            countdownText = "\(clampedDone) of \(denominator) \(unit)"
        }
    }

    private func loadProgressSnapshot() async {
        do {
            let bundle = try await feedService.loadDay(date: date)
            let combined = bundle.now + bundle.upcoming + bundle.completed
            if let instance = combined.first(where: { $0.id == habitId }) {
                await MainActor.run {
                    self.currentInstance = instance
                    self.refreshProgressUI(now: Date())
                }
            }
        } catch {
#if DEBUG
            print("❌ HabitDetailViewModel loadProgressSnapshot failed: \(error.localizedDescription)")
#endif
        }
    }

    private func loadTrackGoal() async {
        do {
            let res = try await supabase.client
                .from("habit_track_goal")
                .select("goal_value,goal_unit")
                .eq("habit_id", value: habitId.uuidString)
                .single()
                .execute()
            if let dict = try JSONSerialization.jsonObject(with: res.data) as? [String: Any] {
                let value = dict["goal_value"] as? Int ?? 0
                let unit = (dict["goal_unit"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                await MainActor.run {
                    self.trackGoalValue = value
                    self.trackGoalUnitValue = (unit?.isEmpty == false ? unit! : HabitUnit.times.rawValue)
                    self.refreshProgressUI(now: Date())
                }
            }
        } catch {
#if DEBUG
            print("⚠️ HabitDetailViewModel loadTrackGoal failed: \(error.localizedDescription)")
#endif
        }
    }

    private func loadRecurrenceDays() async {
        do {
            let recurrenceRes = try await supabase.client
                .from("habit_recurrences")
                .select("frequency")
                .eq("habit_id", value: habitId.uuidString)
                .single()
                .execute()
            let freqDict = try JSONSerialization.jsonObject(with: recurrenceRes.data) as? [String: Any]
            let frequency = freqDict?["frequency"] as? String

            let daysRes = try await supabase.client
                .from("habit_recurrence_days")
                .select("dow")
                .eq("habit_id", value: habitId.uuidString)
                .order("dow", ascending: true)
                .execute()
            var rows: [[String: Any]] = []
            if let arr = try? JSONSerialization.jsonObject(with: daysRes.data) as? [[String: Any]] {
                rows = arr
            }
            let values: [Int] = rows.compactMap { row in
                if let dow = row["dow"] as? Int { return dow }
                if let dow16 = row["dow"] as? Int16 { return Int(dow16) }
                return nil
            }
            let resolved: Set<Int>
            if values.isEmpty {
                resolved = Self.defaultDays(for: frequency)
            } else {
                resolved = Set(values)
            }
            await MainActor.run { self.recurrenceDays = resolved }
        } catch {
#if DEBUG
            print("⚠️ HabitDetailViewModel loadRecurrenceDays failed: \(error.localizedDescription)")
#endif
        }
    }

    private static func defaultDays(for frequency: String?) -> Set<Int> {
        switch frequency {
        case "weekdays":
            return [1,2,3,4,5]
        case "weekends":
            return [6,7]
        default:
            return Set(1...7)
        }
    }

    // MARK: - Actions (MVP stubs)
    func start() { isActive = true }
    func complete() { isActive = false }
    func secondaryAction() { /* pause/break/add-progress */ }

    // MARK: - Formatting
    static func hm(_ timeString: String) -> String {
        let comps = timeString.split(separator: ":"); if comps.count >= 2 { return "\(comps[0]):\(comps[1])" }; return timeString
    }

    static func hms(_ seconds: Int) -> String {
        let h = seconds/3600; let m = (seconds%3600)/60; let s = seconds%60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    private static func prettyDuration(seconds: TimeInterval) -> String {
        let total = Int(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            if minutes > 0 {
                return "\(hours)h \(minutes)m"
            }
            return "\(hours)h"
        }
        if minutes > 0 {
            if secs > 0 {
                return "\(minutes)m \(secs)s"
            }
            return "\(minutes)m"
        }
        return "\(secs)s"
    }
}


