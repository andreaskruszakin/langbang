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

    /// Whether the habit date is in the future (tomorrow or later)
    var isFutureDay: Bool {
        let cal = Date.tv_calendar
        return cal.compare(date, to: Date(), toGranularity: .day) == .orderedDescending
    }

    private var tickTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?
    private let supabase = SupabaseManager.shared
    private let date: Date
    private let feedService: HabitsFeedService
    private var currentInstance: HabitInstance?
    private var scheduleFromTime: String?
    private var scheduleToTime: String?
    private var trackGoalUnitValue: String = HabitUnit.times.rawValue
    private var trackGoalValue: Int = 0
    private var hasLoadedOnce = false
    private var visionGroupId: UUID?

    init(habitId: UUID, kind: HabitKind, date: Date, feedService: HabitsFeedService = SupabaseHabitsFeedService()) {
        self.habitId = habitId
        self.kind = kind
        self.date = date
        self.feedService = feedService
    }

    deinit {
        tickTask?.cancel()
        loadTask?.cancel()
    }

    func onAppear() {
        guard !hasLoadedOnce else { return }
        hasLoadedOnce = true
        refreshAll()
        startTicking()
    }

    func refreshAll() {
        // Cancel any existing load task
        loadTask?.cancel()

        loadTask = Task { [weak self] in
            guard let self else { return }

            self.isLoading = true

            // Load habit meta first (we need title/emoji/vision_group_id for posts and peers)
            await self.loadHabitMeta()

            // Then load the rest in parallel
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await self.loadHabitPosts() }
                group.addTask { await self.loadPeers() }
                group.addTask { await self.loadProgressSnapshot() }
            }

            self.refreshProgressUI(now: Date())
            self.isLoading = false
        }
    }

    private func startTicking() {
        tickTask?.cancel()
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(1))
                    guard let self else { break }
                    self.updateCountdown(now: Date())
                } catch {
                    break // Task was cancelled
                }
            }
        }
    }

    // MARK: - Loads

    private func loadHabitMeta() async {
        do {
            let res = try await supabase.client
                .from("habits")
                .select("title,emoji,vision_group_id")
                .eq("id", value: habitId.uuidString)
                .single()
                .execute()

            if let dict = try JSONSerialization.jsonObject(with: res.data) as? [String: Any] {
                    self.title = (dict["title"] as? String) ?? "Habit"
                    self.emoji = (dict["emoji"] as? String) ?? ""
                if let vgIdStr = dict["vision_group_id"] as? String {
                    self.visionGroupId = UUID(uuidString: vgIdStr)
                }
            }

            // Load type-specific data
            switch kind {
            case .schedule:
                await loadScheduleData()
            case .track:
                await loadTrackGoal()
            case .timer:
                break // Timer data comes from progress snapshot
            }

            await loadRecurrenceDays()
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    private func loadScheduleData() async {
        do {
                let sres = try await supabase.client
                    .from("habit_schedule")
                    .select("from_time,to_time")
                    .eq("habit_id", value: habitId.uuidString)
                    .single()
                    .execute()

                if let dict = try JSONSerialization.jsonObject(with: sres.data) as? [String: Any],
               let from = dict["from_time"] as? String,
               let to = dict["to_time"] as? String {
                    self.scheduleFromTime = from
                    self.scheduleToTime = to
                        self.windowStart = Self.hm(from)
                        self.windowEnd = Self.hm(to)
                        self.updateCountdown(now: Date(), fromTime: from, toTime: to)
                    }
        } catch {
            #if DEBUG
            print("⚠️ HabitDetailViewModel loadScheduleData failed: \(error.localizedDescription)")
            #endif
        }
    }

    private func loadHabitPosts() async {
        guard let currentId = supabase.currentUser?.id else { return }
        guard let visionId = visionGroupId else {
            #if DEBUG
            print("⚠️ HabitDetailViewModel: No vision_group_id for habit \(habitId)")
            #endif
            return
        }

        do {
            // Get friends list
            let friends = try? await supabase.friendsService.fetchFriends()
            var userIds: [UUID] = [currentId]
            if let friends = friends {
                userIds.append(contentsOf: friends.compactMap { UUID(uuidString: $0.id) })
            }

            // Fetch all posts for this vision group from current user and friends
            let userIdStrings = userIds.map { $0.uuidString }
            let res = try await supabase.client
                .from("posts")
                .select("id,user_id,vision_id,image_url_back,image_url_front,created_at")
                .eq("vision_id", value: visionId.uuidString)
                .in("user_id", values: userIdStrings)
                .order("created_at", ascending: false)
                .limit(30)
                .execute()

            let decoder = JSONDecoder.tv()
            let fetchedPosts = try decoder.decode([SupabaseManager.PostModel].self, from: res.data)

            self.posts = fetchedPosts.compactMap { m in
                guard let id = m.id else { return nil }
                return PostTileUI(id: id, backURL: m.image_url_back, frontURL: m.image_url_front)
            }

            #if DEBUG
            print("📸 HabitDetailViewModel: Loaded \(self.posts.count) posts for vision \(visionId)")
            #endif
        } catch {
            #if DEBUG
            print("❌ HabitDetailViewModel loadHabitPosts failed: \(error.localizedDescription)")
            #endif
            self.posts = []
        }
    }

    private func loadPeers() async {
        do {
            let friends = try await supabase.friendsService.fetchFriends()
            let friendIdStrs = friends.map { $0.id }

            // Only filter by habit match if we have title/emoji
            let currentTitle = self.title
            let currentEmoji = self.emoji

            if !currentTitle.isEmpty || !currentEmoji.isEmpty {
                guard !friendIdStrs.isEmpty else {
                    self.peers = []
                    return
                }

                let res = try await supabase.client
                    .from("habits")
                    .select("user_id,title,emoji")
                    .in("user_id", values: friendIdStrs)
                    .execute()

                var matchedIds: Set<String> = []
                if let arr = try? JSONSerialization.jsonObject(with: res.data) as? [[String: Any]] {
                    let myTitle = currentTitle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    let myEmoji = currentEmoji.trimmingCharacters(in: .whitespacesAndNewlines)
                    for r in arr {
                        guard let uid = r["user_id"] as? String else { continue }
                        let t = (r["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        let e = (r["emoji"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                        if (t != nil && t == myTitle) || (e != nil && e == myEmoji) {
                            matchedIds.insert(uid)
                        }
                    }
                }

                let matchedFriends = friends.filter { matchedIds.contains($0.id) }
                self.peers = matchedFriends.prefix(6).map {
                    PeerUI(id: UUID(uuidString: $0.id) ?? UUID(), username: $0.username, avatarURL: $0.profile_image_url)
                }
            } else {
                self.peers = friends.prefix(6).map {
                    PeerUI(id: UUID(uuidString: $0.id) ?? UUID(), username: $0.username, avatarURL: $0.profile_image_url)
                }
            }
        } catch {
            self.peers = []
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

        let cal = Calendar(identifier: .gregorian)
        let components = cal.dateComponents([.year, .month, .day], from: now)

        func makeDate(_ hm: String, dayOffset: Int) -> Date? {
            let parts = hm.split(separator: ":")
            guard parts.count >= 2 else { return nil }
            var c = DateComponents()
            c.year = components.year
            c.month = components.month
            c.day = (components.day ?? 0) + dayOffset
            c.hour = Int(parts[0])
            c.minute = Int(parts[1])
            return cal.date(from: c)
        }

        guard let start = makeDate(f, dayOffset: 0) else { return }
        let endSameDay = makeDate(t, dayOffset: 0)
        let endNextDay = makeDate(t, dayOffset: 1)
        let end = (endSameDay ?? now) <= start ? (endNextDay ?? now) : (endSameDay ?? now)

        if now < start {
            let diff = Int(start.timeIntervalSince(now))
            countdownText = "Starting in " + Self.hms(diff)
            isActive = false
            progressFraction = 0
        } else if now <= end {
            let diff = Int(end.timeIntervalSince(now))
            countdownText = "Ends in " + Self.hms(diff)
            isActive = true
            let total = end.timeIntervalSince(start)
            let elapsed = now.timeIntervalSince(start)
            progressFraction = max(0, min(1, elapsed / total))
        } else {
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
                    self.currentInstance = instance
                    self.refreshProgressUI(now: Date())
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
                self.trackGoalValue = dict["goal_value"] as? Int ?? 0
                let unit = (dict["goal_unit"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                    self.trackGoalUnitValue = (unit?.isEmpty == false ? unit! : HabitUnit.times.rawValue)
                    self.refreshProgressUI(now: Date())
            }
        } catch {
#if DEBUG
            print("⚠️ HabitDetailViewModel loadTrackGoal failed: \(error.localizedDescription)")
#endif
        }
    }

    private func loadRecurrenceDays() async {
        do {
            // Fetch frequency and days in parallel
            async let frequencyTask = supabase.client
                .from("habit_recurrences")
                .select("frequency")
                .eq("habit_id", value: habitId.uuidString)
                .limit(1)
                .execute()

            async let daysTask = supabase.client
                .from("habit_recurrence_days")
                .select("dow")
                .eq("habit_id", value: habitId.uuidString)
                .order("dow", ascending: true)
                .execute()

            let (recurrenceRes, daysRes) = try await (frequencyTask, daysTask)

            let freqDict = try? JSONSerialization.jsonObject(with: recurrenceRes.data) as? [[String: Any]]
            let frequency = freqDict?.first?["frequency"] as? String

            var values: [Int] = []
            if let arr = try? JSONSerialization.jsonObject(with: daysRes.data) as? [[String: Any]] {
                values = arr.compactMap { row in
                if let dow = row["dow"] as? Int { return dow }
                if let dow16 = row["dow"] as? Int16 { return Int(dow16) }
                return nil
            }
            }

            self.recurrenceDays = values.isEmpty ? Self.defaultDays(for: frequency) : Set(values)
        } catch {
#if DEBUG
            print("⚠️ HabitDetailViewModel loadRecurrenceDays failed: \(error.localizedDescription)")
#endif
        }
    }

    private static func defaultDays(for frequency: String?) -> Set<Int> {
        switch frequency {
        case "weekdays": return [1, 2, 3, 4, 5]
        case "weekends": return [6, 7]
        default: return Set(1...7)
        }
    }

    // MARK: - Actions

    func start() { isActive = true }
    func complete() { isActive = false }
    func secondaryAction() { /* pause/break/add-progress */ }

    // MARK: - Formatting

    static func hm(_ timeString: String) -> String {
        let comps = timeString.split(separator: ":")
        guard comps.count >= 2 else { return timeString }
        return "\(comps[0]):\(comps[1])"
    }

    static func hms(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    private static func prettyDuration(seconds: TimeInterval) -> String {
        let total = Int(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60

        if hours > 0 {
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        }
        if minutes > 0 {
            return secs > 0 ? "\(minutes)m \(secs)s" : "\(minutes)m"
        }
        return "\(secs)s"
    }
}


