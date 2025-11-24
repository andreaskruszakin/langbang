import Foundation
import SwiftUI
import Supabase
import Realtime
import Combine

// MARK: - ViewModel for HabitsView

@MainActor
final class HabitsViewModel: ObservableObject {
    @Published var selectedDate: Date = Date()
    @Published var nowItems: [HabitInstance] = []
    @Published var upcomingItems: [HabitInstance] = []
    @Published var completedItems: [HabitInstance] = []
    /// Consecutive-day streak (up to `selectedDate`) where the user has
    /// completed at least one habit. Drives the "DAY STREAK" flame overlay.
    @Published var dayStreak: Int = 0
    @Published var isLoading: Bool = false
    @Published var isStale: Bool = false
    @Published var error: String?

    private let service: HabitsFeedService
    private var cache: [String: (date: Date, bundle: HabitDayBundle, progress: [DayProgress])] = [:]
    private let ttl: TimeInterval = 120
    private var realtimeSubscription: RealtimeSubscription?
    private var activeRealtimeDayKey: String?
    private var reloadDebounce: Task<Void, Never>?
    private var cancellables: Set<AnyCancellable> = []
    private var hasAnyHabits: Bool = false

    let progressStore = DayProgressStore()

    init(service: HabitsFeedService = SupabaseHabitsFeedService()) {
        self.service = service
        $selectedDate
            .map { $0.tv_dayKey() }
            .removeDuplicates()
            .sink { [weak self] _ in
                guard let self else { return }
                self.subscribeRealtime(for: self.selectedDate)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .habitCreated)
            .sink { [weak self] _ in
                guard let self else { return }
                Task { await self.load(force: true) }
            }
            .store(in: &cancellables)
    }

    func onAppear() {
        Task {
            await load()
            await refreshDayStreak(asOf: selectedDate)
        }
        if hasAnyHabits, realtimeSubscription == nil {
            subscribeRealtime(for: selectedDate)
        }
    }

    func onChangeDay(_ day: Date) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            selectedDate = day
        }
        Task {
            await load()
            await refreshDayStreak(asOf: day)
        }
    }

    func refresh() {
        Task { await load(force: true) }
    }

    func stopRealtime(reason: String = "teardown") {
        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.releaseRealtime(reason: reason)
        }
    }

    deinit {
        let subscription = realtimeSubscription
        Task {
            await subscription?.cancel(reason: "deinit")
        }
    }

    func start(habitId: UUID) {
        Task {
            do { try await service.start(habitId: habitId, date: selectedDate); await load(force: true) } catch { self.error = error.localizedDescription }
        }
    }

    func complete(habitId: UUID) {
        Task {
            do {
                _ = try await service.complete(habitId: habitId, date: selectedDate)
                await load(force: true)
                await refreshDayStreak(asOf: selectedDate)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    func updateTrackProgress(habitId: UUID, ratio: Double) {
        Task {
            do { try await service.setTrackProgress(habitId: habitId, date: selectedDate, ratio: ratio); await load(force: true) } catch { self.error = error.localizedDescription }
        }
    }

    // MARK: - Loading
    func load(force: Bool = false) async {
        let key = selectedDate.tv_dayKey()
#if DEBUG
        print("[HabitsViewModel] load(dateKey=\(key), force=\(force))")
#endif
        if !force, let cached = cache[key], Date().timeIntervalSince(cached.date) < ttl {
            apply(bundle: cached.bundle, dayProgress: cached.progress)
            return
        }
        isLoading = true
        error = nil
        do {
            let (bundle, progress) = try await service.loadDayWithProgress(date: selectedDate)
            cache[key] = (Date(), bundle, progress)
            apply(bundle: bundle, dayProgress: progress)
            isLoading = false
            isStale = false
        } catch {
#if DEBUG
            print("❌ [HabitsViewModel] load error: \(error)")
#endif
            self.error = error.localizedDescription
            isLoading = false
            isStale = true
        }
    }

    private func apply(bundle: HabitDayBundle, dayProgress: [DayProgress]) {
        let previousHasHabits = hasAnyHabits
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            nowItems = bundle.now
            upcomingItems = bundle.upcoming
            completedItems = bundle.completed
            progressStore.update(progresses: dayProgress)
            // Ensure the selected day's progress matches the on-screen bundle counts
            let totalForSelected = bundle.now.count + bundle.upcoming.count + bundle.completed.count
            if totalForSelected > 0 {
                let override = DayProgress(
                    dayKey: bundle.dateKey,
                    total: totalForSelected,
                    completed: bundle.completed.count
                )
                progressStore.upsert(override)
            }
        }
#if DEBUG
        progressStore.logDebugSnapshot(prefix: "apply")
        print("[HabitsViewModel] apply now=\(nowItems.count) upcoming=\(upcomingItems.count) completed=\(completedItems.count)")
#endif
        hasAnyHabits = !(nowItems.isEmpty && upcomingItems.isEmpty && completedItems.isEmpty)

        if hasAnyHabits {
            if !previousHasHabits {
                subscribeRealtime(for: selectedDate)
            }
        } else if realtimeSubscription != nil {
            Task { await releaseRealtime(reason: "no-habits") }
        }
    }


    // MARK: - Realtime
    private func releaseRealtime(reason: String) async {
        guard let subscription = realtimeSubscription else { return }
        realtimeSubscription = nil
        activeRealtimeDayKey = nil
        await subscription.cancel(reason: reason)
    }

    private func subscribeRealtime(for day: Date) {
        let dayKey = day.tv_dayKey()
        guard !dayKey.isEmpty else { return }
        guard hasAnyHabits else {
            Task { await releaseRealtime(reason: "no-habits") }
            return
        }
        let manager = SupabaseManager.shared

        // Avoid re-subscribing if we're already watching the same day.
        if activeRealtimeDayKey == dayKey, realtimeSubscription != nil {
            return
        }

        Task { [weak self] in
            guard let self else { return }
            await self.releaseRealtime(reason: "switch-day")
            let key = RealtimeChannelKey(schema: "public", table: "habit_occurrences+habit_progress", filter: "day_key=eq.\(dayKey)")
            do {
                let subscription = try await manager.realtimeRegistry.makeSubscription(key: key, source: "HabitsViewModel") { channel in
                    channel.onPostgresChange(InsertAction.self, schema: "public", table: "habit_occurrences", filter: "day_key=eq.\(dayKey)") { [weak self] _ in
                        Task { @MainActor in self?.scheduleReload() }
                    }
                    channel.onPostgresChange(UpdateAction.self, schema: "public", table: "habit_occurrences", filter: "day_key=eq.\(dayKey)") { [weak self] _ in
                        Task { @MainActor in self?.scheduleReload() }
                    }
                    channel.onPostgresChange(DeleteAction.self, schema: "public", table: "habit_occurrences", filter: "day_key=eq.\(dayKey)") { [weak self] _ in
                        Task { @MainActor in self?.scheduleReload() }
                    }
                    channel.onPostgresChange(InsertAction.self, schema: "public", table: "habit_progress") { [weak self] _ in
                        Task { @MainActor in self?.scheduleReload() }
                    }
                    channel.onPostgresChange(UpdateAction.self, schema: "public", table: "habit_progress") { [weak self] _ in
                        Task { @MainActor in self?.scheduleReload() }
                    }
                }
                await MainActor.run {
                    self.realtimeSubscription = subscription
                    self.activeRealtimeDayKey = dayKey
                }
            } catch {
                #if DEBUG
                print("[HabitsViewModel] Failed to subscribe realtime: \(error.localizedDescription)")
                #endif
            }
        }
    }

    private func scheduleReload() {
        reloadDebounce?.cancel()
        reloadDebounce = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            await self?.load(force: true)
        }
    }

    func fraction(for dayKey: String) -> Double {
        progressStore.fraction(for: dayKey)
    }

    // MARK: - Streaks

    /// Refreshes the user's day-streak value (consecutive days with at least
    /// one completed habit) as of the given date.
    func refreshDayStreak(asOf date: Date) async {
        guard let userId = SupabaseManager.shared.currentUser?.id else { return }
        do {
            let value = try await AnalyticsService.shared.dayStreak(for: userId, asOf: date)
            dayStreak = max(0, value)
        } catch {
            #if DEBUG
            print("⚠️ [HabitsViewModel] refreshDayStreak failed: \(error.localizedDescription)")
            #endif
        }
    }
}

extension Notification.Name {
    static let habitCreated = Notification.Name("habitCreated")
}


