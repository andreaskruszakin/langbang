import Foundation
import Network
import Combine

// MARK: - Offline mutation queue for habit occurrences

/// Persisted queue for occurrence mutations; auto-flushes when connectivity returns.
@MainActor
final class OfflineMutationQueue: ObservableObject {
    static let shared = OfflineMutationQueue()

    enum MutationType: Codable, Equatable {
        case start
        case complete
        case uncomplete
        case setProgress(Double)
    }

    struct Mutation: Codable, Identifiable {
        let id: UUID
        let habitId: UUID
        let date: Date
        let type: MutationType
        var retryCount: Int = 0
        var lastAttempt: Date?

        init(habitId: UUID, date: Date, type: MutationType) {
            self.id = UUID()
            self.habitId = habitId
            self.date = date
            self.type = type
        }
    }

    @Published private(set) var pendingCount: Int = 0
    @Published private(set) var isOnline: Bool = true

    private let storage = MutationStorage()
    private let monitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "habit.offline.monitor", qos: .utility)
    private let maxRetries = 5
    private var flushTask: Task<Void, Never>?
    private var habitRepository: HabitRepositoryProtocol?
    private var edgeRepository: EdgeRepositoryProtocol?
    private var habitSummaryRepository: HabitSummaryRepositoryProtocol?
    private var sessionProvider: AuthSessionProviding?

    private var fileURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("habit_offline_queue.json")
    }

    init() {
        Task { await loadFromDisk() }
        startNetworkMonitor()
    }

    deinit {
        monitor.cancel()
    }

    // MARK: - Public

    func enqueue(_ mutation: Mutation) {
        Task {
            await storage.append(mutation)
            let count = await storage.count
            await MainActor.run { self.pendingCount = count }
            await saveToDisk()
            HabitLogger.info("OfflineQueue: enqueued \(mutation.type) for \(mutation.habitId)")
        }
    }

    /// Flush pending mutations using the provided service. Uses exponential backoff.
    func flush(using service: OccurrenceServiceType) async {
        let toRetry = await storage.takeAll()
        guard !toRetry.isEmpty else { return }
        HabitLogger.info("OfflineQueue: flushing \(toRetry.count) mutations")

        var stillPending: [Mutation] = []
        for var mutation in toRetry {
            // Exponential backoff check
            if let lastAttempt = mutation.lastAttempt {
                let backoff = pow(2.0, Double(mutation.retryCount))
                let minWait = min(backoff, 60) // cap at 60s
                if Date().timeIntervalSince(lastAttempt) < minWait {
                    stillPending.append(mutation)
                    continue
                }
            }

            do {
                switch mutation.type {
                case .start:
                    try await service.start(habitId: mutation.habitId, date: mutation.date)
                case .complete:
                    _ = try await service.complete(habitId: mutation.habitId, date: mutation.date)
                case .uncomplete:
                    try await service.uncomplete(habitId: mutation.habitId, date: mutation.date)
                case .setProgress(let ratio):
                    try await service.setTrackProgress(habitId: mutation.habitId, date: mutation.date, ratio: ratio)
                }
                HabitLogger.debug("OfflineQueue: flushed \(mutation.type) for \(mutation.habitId)")
            } catch {
                mutation.retryCount += 1
                mutation.lastAttempt = Date()
                if mutation.retryCount < maxRetries {
                    stillPending.append(mutation)
                    HabitLogger.warn("OfflineQueue: retry \(mutation.retryCount) for \(mutation.habitId)")
                } else {
                    HabitLogger.error("OfflineQueue: dropped after \(maxRetries) retries: \(mutation.habitId)")
                }
            }
        }

        if !stillPending.isEmpty {
            await storage.appendAll(stillPending)
        }
        let count = await storage.count
        await MainActor.run { self.pendingCount = count }
        await saveToDisk()
    }

    func clearAll() {
        Task {
            await storage.clear()
            await MainActor.run { self.pendingCount = 0 }
            await saveToDisk()
        }
    }

    func configure(
        habitRepository: HabitRepositoryProtocol,
        edgeRepository: EdgeRepositoryProtocol,
        habitSummaryRepository: HabitSummaryRepositoryProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.habitRepository = habitRepository
        self.edgeRepository = edgeRepository
        self.habitSummaryRepository = habitSummaryRepository
        self.sessionProvider = sessionProvider
    }

    // MARK: - Network monitoring

    private func startNetworkMonitor() {
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                guard let self else { return }
                let wasOffline = !self.isOnline
                self.isOnline = (path.status == .satisfied)
                if wasOffline && self.isOnline {
                    HabitLogger.info("OfflineQueue: network restored, scheduling flush")
                    self.scheduleAutoFlush()
                }
            }
        }
        monitor.start(queue: monitorQueue)
    }

    private func scheduleAutoFlush() {
        flushTask?.cancel()
        flushTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5s debounce
            guard let self, !Task.isCancelled else { return }
            guard let habitRepository,
                  let edgeRepository,
                  let habitSummaryRepository,
                  let sessionProvider else {
                return
            }
            let service = HabitOccurrenceMutationService(
                habitRepository: habitRepository,
                edgeRepository: edgeRepository,
                habitSummaryRepository: habitSummaryRepository,
                sessionProvider: sessionProvider
            )
            await self.flush(using: service)
        }
    }

    // MARK: - Persistence

    private func saveToDisk() async {
        guard let url = fileURL else { return }
        let data = await storage.getAll()
        do {
            let encoded = try JSONEncoder().encode(data)
            try encoded.write(to: url, options: .atomic)
        } catch {
            HabitLogger.error("OfflineQueue: failed to save: \(error.localizedDescription)")
        }
    }

    private func loadFromDisk() async {
        guard let url = fileURL, FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode([Mutation].self, from: data)
            await storage.appendAll(decoded)
            let count = await storage.count
            await MainActor.run { self.pendingCount = count }
            HabitLogger.info("OfflineQueue: loaded \(decoded.count) pending mutations from disk")
        } catch {
            HabitLogger.warn("OfflineQueue: failed to load: \(error.localizedDescription)")
        }
    }
}

// MARK: - Actor-based storage (Swift 6 safe)

private actor MutationStorage {
    private var mutations: [OfflineMutationQueue.Mutation] = []

    var count: Int { mutations.count }

    func append(_ mutation: OfflineMutationQueue.Mutation) {
        mutations.append(mutation)
    }

    func appendAll(_ items: [OfflineMutationQueue.Mutation]) {
        mutations.append(contentsOf: items)
    }

    func takeAll() -> [OfflineMutationQueue.Mutation] {
        let result = mutations
        mutations.removeAll()
        return result
    }

    func getAll() -> [OfflineMutationQueue.Mutation] {
        mutations
    }

    func clear() {
        mutations.removeAll()
    }
}

// MARK: - Decorator

/// Decorator that queues mutations when the underlying service fails (e.g., offline).
final class QueuedOccurrenceService: OccurrenceServiceType {
    private let base: OccurrenceServiceType
    private let queue: OfflineMutationQueue

    init(base: OccurrenceServiceType,
         queue: OfflineMutationQueue) {
        self.base = base
        self.queue = queue
    }

    func start(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        do {
            try await base.start(habitId: habitId, date: date, ifUnchangedSince: ifUnchangedSince)
        } catch {
            if isNetworkError(error) {
                await queue.enqueue(.init(habitId: habitId, date: date, type: .start))
            }
            throw error
        }
    }

    @discardableResult
    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws -> HabitCompletion {
        do {
            return try await base.complete(habitId: habitId, date: date, ifUnchangedSince: ifUnchangedSince)
        } catch {
            if isNetworkError(error) {
                await queue.enqueue(.init(habitId: habitId, date: date, type: .complete))
            }
            throw error
        }
    }

    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        do {
            try await base.uncomplete(habitId: habitId, date: date, ifUnchangedSince: ifUnchangedSince)
        } catch {
            if isNetworkError(error) {
                await queue.enqueue(.init(habitId: habitId, date: date, type: .uncomplete))
            }
            throw error
        }
    }

    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date? = nil) async throws {
        do {
            try await base.setTrackProgress(habitId: habitId, date: date, ratio: ratio, ifUnchangedSince: ifUnchangedSince)
        } catch {
            if isNetworkError(error) {
                await queue.enqueue(.init(habitId: habitId, date: date, type: .setProgress(ratio)))
            }
            throw error
        }
    }

    /// Expose manual flush so view models can retry pending mutations.
    func flushPending() async {
        await queue.flush(using: base)
    }

    private func isNetworkError(_ error: Error) -> Bool {
        let nsError = error as NSError
        // Common network error codes
        let networkCodes = [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost,
                           NSURLErrorTimedOut, NSURLErrorCannotConnectToHost]
        return networkCodes.contains(nsError.code) || nsError.domain == NSURLErrorDomain
    }
}
