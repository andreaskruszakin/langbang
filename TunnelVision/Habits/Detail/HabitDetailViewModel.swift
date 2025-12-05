import Foundation
import SwiftUI

@MainActor
final class HabitDetailViewModel: ObservableObject {
    enum HabitKind { case schedule, timer, track }

    /// Snapshot of habit data for instant loading (passed from HabitsView)
    struct InitialData {
        let title: String
        let emoji: String
        let progress: HabitProgress
        let completed: Bool
        let startAt: Date?
        let endAt: Date?
        
        init(from instance: HabitInstance) {
            self.title = instance.name
            self.emoji = instance.emoji
            self.progress = instance.progress
            self.completed = instance.completed
            self.startAt = instance.startAt
            self.endAt = instance.endAt
        }
    }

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
    @Published var isActive: Bool = false
    @Published var isCompleted: Bool = false
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var recurrenceDays: Set<Int> = [] {
        didSet {
            // Recompute summary when recurrence changes
#if DEBUG
            print("🧭 [HabitDetailVM] recurrenceDays updated for \(habitId): \(recurrenceDays.sorted())")
#endif
            updateSummaryText()
        }
    }
    @Published var streakCount: Int = 0
    /// Summary line like "2/2 l · daily" for the header
    @Published var summaryText: String = ""

    /// Whether the habit date is in the future (tomorrow or later)
    var isFutureDay: Bool {
        let cal = Date.tv_calendar
        return cal.compare(date, to: Date(), toGranularity: .day) == .orderedDescending
    }

    var loadTask: Task<Void, Never>?
    let date: Date
    let feedService: HabitsFeedService
    let dataService: HabitDetailDataServiceType
    let progressService: HabitDetailProgressServiceType
    let statsService: HabitStatsServiceType
    let ticker: HabitTickerType
    var currentInstance: HabitInstance?
    var scheduleFromTime: String?
    var scheduleToTime: String?
    var trackGoalUnitValue: String = HabitUnit.times.rawValue
    var trackGoalValue: Int = 0
    var hasLoadedOnce = false
    let initialData: InitialData?
    var shouldLoadMeta: Bool
    var shouldLoadRecurrence: Bool
    private var hasRequestedRecurrenceFallback = false

    init(
        habitId: UUID,
        kind: HabitKind,
        date: Date,
        initialData: InitialData? = nil,
        feedService: HabitsFeedService = SupabaseHabitsFeedService(),
        dataService: HabitDetailDataServiceType = SupabaseHabitDetailDataService(),
        progressService: HabitDetailProgressServiceType = SupabaseHabitDetailProgressService(),
        statsService: HabitStatsServiceType = HabitStatsService(queryService: SupabaseHabitQueryService()),
        ticker: HabitTickerType = HabitTicker()
    ) {
        self.habitId = habitId
        self.kind = kind
        self.date = date
        self.initialData = initialData
        self.feedService = feedService
        self.dataService = dataService
        self.progressService = progressService
        self.statsService = statsService
        self.ticker = ticker
        self.shouldLoadMeta = initialData == nil
        self.shouldLoadRecurrence = true
        
        // Apply initial data immediately for instant display
        if let data = initialData {
            applyInitialData(data)
        }
    }
    
    /// Apply cached data immediately for instant UI
    private func applyInitialData(_ data: InitialData) {
        self.title = data.title
        self.emoji = data.emoji
        self.isCompleted = data.completed
        
        // Set progress based on type (don't set summaryText here - wait for recurrence to load)
        switch kind {
        case .timer:
            if case .time(let total, let remaining) = data.progress {
                let elapsed = total - remaining
                self.progressFraction = total > 0 ? elapsed / total : 0
                
                // For timer: show start time → end time
                if let startAt = data.startAt {
                    let endAt = startAt.addingTimeInterval(total)
                    self.windowStart = Self.formatTime(startAt)
                    self.windowEnd = Self.formatTime(endAt)
                } else {
                    // Not started yet - show duration
                    self.windowStart = "0m"
                    self.windowEnd = Self.prettyDuration(seconds: total)
                }
                
                if data.completed {
                    self.countdownText = "Completed"
                    self.progressFraction = 1.0
                } else if remaining > 0 {
                    self.countdownText = "Ends in \(Self.hms(Int(remaining)))"
                    self.isActive = data.startAt != nil
                } else {
                    self.countdownText = "Ready"
                }
            }
            
        case .track:
            if case .reps(let done, let total) = data.progress {
                self.progressFraction = total > 0 ? Double(done) / Double(total) : 0
                
                if total > 1 {
                    // Show progress if there's a real goal (total > 1)
                    self.windowStart = "\(done)"
                    self.windowEnd = "\(total)"
                    self.countdownText = data.completed ? "Completed" : "\(done) of \(total)"
                } else {
                    // No goal set - hide progress labels
                    self.windowStart = ""
                    self.windowEnd = ""
                    self.countdownText = data.completed ? "Completed" : "Today"
                }
                
                if data.completed {
                    self.progressFraction = 1.0
                } else {
                    self.isActive = done > 0
                }
            }
            
        case .schedule:
            if case .time(let total, let remaining) = data.progress {
                let elapsed = total - remaining
                self.progressFraction = total > 0 ? elapsed / total : 0
                
                // For schedule: show time range (will be updated from loadScheduleData)
                if let startAt = data.startAt, let endAt = data.endAt {
                    self.windowStart = Self.formatTime(startAt)
                    self.windowEnd = Self.formatTime(endAt)
                } else {
                    self.windowStart = Self.prettyDuration(seconds: elapsed)
                    self.windowEnd = Self.prettyDuration(seconds: total)
                }
                
                if data.completed {
                    self.countdownText = "Completed"
                    self.progressFraction = 1.0
                } else if remaining > 0 {
                    self.countdownText = "Ends in \(Self.hms(Int(remaining)))"
                    self.isActive = data.startAt != nil
                } else {
                    self.countdownText = "Ready"
                }
            }
        }
    }
    
    /// Formats a Date to HH:mm time string
    static func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
    
    /// Returns a human-readable frequency label based on recurrence days
    var frequencyLabel: String {
        let days = recurrenceDays
        if days.isEmpty { return "Custom" }
        if days.count == 7 { return "Daily" }
        if days == Set([1, 2, 3, 4, 5]) { return "Weekdays" }
        if days == Set([6, 7]) { return "Weekends" }
        let names = ["", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        let sorted = days.sorted()
        if sorted.count == 1, let day = sorted.first, day >= 1 && day <= 7 {
            return "Every \(names[day])"
        }
        if sorted.count <= 3 {
            let label = sorted.compactMap { ($0 >= 1 && $0 <= 7) ? names[$0] : nil }.joined(separator: "/")
            return label.isEmpty ? "Custom" : "Every \(label)"
        }
        return "\(sorted.count)x/week"
    }

    deinit {
        ticker.stop()
        loadTask?.cancel()
    }

    func onAppear() {
        guard !hasLoadedOnce else { return }
        hasLoadedOnce = true
        
        // If we have initial data, don't show loading - just refresh in background
        if initialData != nil {
            refreshInBackground()
        } else {
            refreshAll()
        }
        
        startTicking()
        // Load streak count for completed habits
        Task { await refreshStreakCount() }
    }

    func onDisappear() {
        ticker.stop()
        loadTask?.cancel()
    }
    
    /// Refresh data in background without showing loading indicator (used when we have cached data)
    private func refreshInBackground() {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            await self.loadDetailData()
            await self.loadProgressSnapshot()
            self.updateSummaryText()
            self.refreshProgressUI(now: Date())
        }
    }

    func refreshAll() {
        // Cancel any existing load task
        loadTask?.cancel()

        loadTask = Task { [weak self] in
            guard let self else { return }

            // Only show loading if we don't have initial data
            if self.initialData == nil {
                self.isLoading = true
            }

            await self.loadDetailData()
            await self.loadProgressSnapshot()
            self.updateSummaryText()
            self.refreshProgressUI(now: Date())
            self.isLoading = false
        }
    }

    private func startTicking() {
        ticker.start(interval: .seconds(1)) { [weak self] in
            guard let self else { return }
            self.updateCountdown(now: Date())
        }
    }

    // MARK: - Loads

    private func loadDetailData() async {
        do {
            async let metaTask = shouldLoadMeta ? dataService.loadMeta(habitId: habitId) : nil
            async let scheduleTask = dataService.loadSchedule(habitId: habitId)
            async let trackTask = dataService.loadTrackGoal(habitId: habitId)
            async let recurrenceTask = shouldLoadRecurrence ? dataService.loadRecurrenceDays(habitId: habitId) : nil

            let meta = try await metaTask
            let schedule = try await scheduleTask
            let trackGoal = try await trackTask
            let recurrence = try await recurrenceTask

            if let meta {
                self.title = meta.title
                self.emoji = meta.emoji
                shouldLoadMeta = false
            }
            if let recurrence {
                self.recurrenceDays = recurrence
                shouldLoadRecurrence = false
                hasRequestedRecurrenceFallback = true
            }

            if let schedule = schedule {
                self.scheduleFromTime = schedule.from
                self.scheduleToTime = schedule.to
                self.windowStart = Self.hm(schedule.from)
                self.windowEnd = Self.hm(schedule.to)
            }

            if let trackGoal = trackGoal {
                self.trackGoalValue = trackGoal.value
                self.trackGoalUnitValue = trackGoal.unit
            }

            updateSummaryText()
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    // MARK: - Countdown / Progress

    func loadProgressSnapshot() async {
        do {
            if let instance = try await progressService.loadProgressSnapshot(habitId: habitId, date: date) {
                self.currentInstance = instance
                // Use ONLY the instance.completed flag from the backend
                // Don't override based on which list it's in (that can be stale)
                self.isCompleted = instance.completed
                
                #if DEBUG
                print("📊 [HabitDetailVM] loadProgressSnapshot: completed=\(instance.completed), progress=\(instance.progress)")
                #endif
                
                if instance.completed {
                    self.progressFraction = 1.0
                    #if DEBUG
                    print("📊 [HabitDetailVM] Setting progressFraction=1.0 because completed=true")
                    #endif
                } else {
                    // Reset progress fraction based on actual progress data
                    switch instance.progress {
                    case .reps(let done, let total):
                        self.progressFraction = total > 0 ? Double(done) / Double(total) : 0
                        self.windowStart = "\(done)"
                        self.windowEnd = "\(total)"
                        #if DEBUG
                        print("📊 [HabitDetailVM] Reps: done=\(done), total=\(total), progressFraction=\(self.progressFraction)")
                        #endif
                    case .time(let total, let remaining):
                        let elapsed = total - remaining
                        self.progressFraction = total > 0 ? elapsed / total : 0
                        #if DEBUG
                        print("📊 [HabitDetailVM] Time: total=\(total), remaining=\(remaining), elapsed=\(elapsed), progressFraction=\(self.progressFraction)")
                        #endif
                    }
                    self.refreshProgressUI(now: Date())
                }
            }
            // If recurrence still missing, trigger a one-time fallback fetch
            if recurrenceDays.isEmpty && !hasRequestedRecurrenceFallback {
                hasRequestedRecurrenceFallback = true
                Task { [weak self] in
                    guard let self else { return }
                    if let rec = try? await dataService.loadRecurrenceDays(habitId: habitId) {
                        await MainActor.run {
                            self.recurrenceDays = rec
                        }
                    }
                }
            }
        } catch {
#if DEBUG
            print("❌ HabitDetailViewModel loadProgressSnapshot failed: \(error.localizedDescription)")
#endif
        }
    }

}


