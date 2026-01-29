import Foundation
import Network
import Observation

// MARK: - Offline outbox for habit mutations

/// Persisted outbox for habit create/update/delete + block updates; auto-flushes when connectivity returns.
@MainActor
@Observable
final class HabitOutboxQueue {
    enum MutationType: String, Codable {
        case create
        case update
        case delete
        case replaceBlocks
    }

    struct Mutation: Codable, Identifiable {
        let id: UUID
        let habitId: UUID
        let type: MutationType
        let draft: HabitDraftSnapshot?
        let blockPayloads: [HabitBlockPayload]
        let createdAt: Date
        var retryCount: Int
        var lastAttempt: Date?

        init(
            habitId: UUID,
            type: MutationType,
            draft: HabitDraftSnapshot? = nil,
            blockPayloads: [HabitBlockPayload] = []
        ) {
            self.id = UUID()
            self.habitId = habitId
            self.type = type
            self.draft = draft
            self.blockPayloads = blockPayloads
            self.createdAt = Date()
            self.retryCount = 0
            self.lastAttempt = nil
        }
    }

    private(set) var pendingCount: Int = 0
    private(set) var isOnline: Bool = true

    private let storage = HabitOutboxStorage()
    private let monitor: NWPathMonitor
    private let monitorQueue = DispatchQueue(label: "habit.outbox.monitor", qos: .utility)
    private let maxRetries = 5
    private var flushTask: Task<Void, Never>?

    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let defaultVisionProvider: DefaultVisionProviding
    private let draftCache: HabitDraftCache
    private let shieldRepository: ShieldRepository

    private var fileURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("habit_outbox.json")
    }

    init(
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        defaultVisionProvider: DefaultVisionProviding,
        draftCache: HabitDraftCache,
        shieldRepository: ShieldRepository,
        monitor: NWPathMonitor = NWPathMonitor()
    ) {
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
        self.defaultVisionProvider = defaultVisionProvider
        self.draftCache = draftCache
        self.shieldRepository = shieldRepository
        self.monitor = monitor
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
            HabitLogger.info("HabitOutbox: enqueued \(mutation.type) for \(mutation.habitId)")
        }
    }

    func flush() async {
        let toRetry = await storage.takeAll()
        guard !toRetry.isEmpty else { return }
        HabitLogger.info("HabitOutbox: flushing \(toRetry.count) mutations")

        let habitService = HabitMutationService(
            habitRepository: habitRepository,
            sessionProvider: sessionProvider,
            defaultVisionProvider: defaultVisionProvider,
            draftCache: draftCache,
            shieldRepository: shieldRepository,
            outbox: nil,
            queueOnNetworkError: false
        )
        let blockService = HabitBlockConfigService(habitRepository: habitRepository)

        var stillPending: [Mutation] = []

        for var mutation in toRetry.sorted(by: { $0.createdAt < $1.createdAt }) {
            if let lastAttempt = mutation.lastAttempt {
                let backoff = pow(2.0, Double(mutation.retryCount))
                let minWait = min(backoff, 60)
                if Date().timeIntervalSince(lastAttempt) < minWait {
                    stillPending.append(mutation)
                    continue
                }
            }

            do {
                switch mutation.type {
                case .create:
                    guard let draft = mutation.draft?.toDraft() else { break }
                    _ = try await habitService.createHabit(from: draft, withId: mutation.habitId)
                    if !mutation.blockPayloads.isEmpty {
                        try await blockService.replaceBlocks(for: mutation.habitId, payloads: mutation.blockPayloads)
                    }
                case .update:
                    guard let draft = mutation.draft?.toDraft() else { break }
                    _ = try await habitService.updateHabit(id: mutation.habitId, from: draft)
                    if !mutation.blockPayloads.isEmpty {
                        try await blockService.replaceBlocks(for: mutation.habitId, payloads: mutation.blockPayloads)
                    }
                case .delete:
                    try await habitService.deleteHabit(id: mutation.habitId)
                case .replaceBlocks:
                    try await blockService.replaceBlocks(for: mutation.habitId, payloads: mutation.blockPayloads)
                }
                HabitLogger.debug("HabitOutbox: flushed \(mutation.type) for \(mutation.habitId)")
            } catch {
                mutation.retryCount += 1
                mutation.lastAttempt = Date()
                if mutation.retryCount < maxRetries {
                    stillPending.append(mutation)
                    HabitLogger.warn("HabitOutbox: retry \(mutation.retryCount) for \(mutation.habitId)")
                } else {
                    HabitLogger.error("HabitOutbox: dropped after \(maxRetries) retries: \(mutation.habitId)")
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

    // MARK: - Network monitoring

    private func startNetworkMonitor() {
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                guard let self else { return }
                let wasOffline = !self.isOnline
                self.isOnline = (path.status == .satisfied)
                if wasOffline && self.isOnline {
                    HabitLogger.info("HabitOutbox: network restored, scheduling flush")
                    self.scheduleAutoFlush()
                }
            }
        }
        monitor.start(queue: monitorQueue)
    }

    private func scheduleAutoFlush() {
        flushTask?.cancel()
        flushTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard let self, !Task.isCancelled else { return }
            await self.flush()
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
            HabitLogger.error("HabitOutbox: failed to save: \(error.localizedDescription)")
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
            HabitLogger.info("HabitOutbox: loaded \(decoded.count) pending mutations from disk")
        } catch {
            HabitLogger.warn("HabitOutbox: failed to load: \(error.localizedDescription)")
        }
    }
}

// MARK: - Draft snapshot

struct HabitDraftSnapshot: Codable {
    let existingHabitId: UUID?
    let name: String
    let emoji: String?
    let type: HabitType
    let selectedDays: Set<Int>
    let reminderOn: Bool
    let reminderAt: DateComponents?
    let timezone: String?
    let visionId: UUID?
    let visionTag: String?
    let visionEmoji: String?
    let blockedApps: [String]
    let fromTime: DateComponents?
    let toTime: DateComponents?
    let goalEnabled: Bool
    let goalValue: Int?
    let goalUnit: String?
    let durationSeconds: Int?

    init(draft: HabitDraft) {
        self.existingHabitId = draft.existingHabitId
        self.name = draft.name
        self.emoji = draft.emoji
        self.type = draft.type
        self.selectedDays = draft.selectedDays
        self.reminderOn = draft.reminderOn
        self.reminderAt = draft.reminderAt
        self.timezone = draft.timezone
        self.visionId = draft.visionId
        self.visionTag = draft.visionTag
        self.visionEmoji = draft.visionEmoji
        self.blockedApps = draft.blockedApps
        self.fromTime = draft.fromTime
        self.toTime = draft.toTime
        self.goalEnabled = draft.goalEnabled
        self.goalValue = draft.goalValue
        self.goalUnit = draft.goalUnit
        self.durationSeconds = draft.durationSeconds
    }

    func toDraft() -> HabitDraft {
        HabitDraft(
            existingHabitId: existingHabitId,
            name: name,
            emoji: emoji,
            type: type,
            selectedDays: selectedDays,
            reminderOn: reminderOn,
            reminderAt: reminderAt,
            timezone: timezone,
            visionId: visionId,
            visionTag: visionTag,
            visionEmoji: visionEmoji,
            fromTime: fromTime,
            toTime: toTime,
            goalEnabled: goalEnabled,
            goalValue: goalValue,
            goalUnit: goalUnit,
            durationSeconds: durationSeconds,
            blockedApps: blockedApps
        )
    }
}

// MARK: - Actor-based storage

private actor HabitOutboxStorage {
    private var mutations: [HabitOutboxQueue.Mutation] = []

    var count: Int { mutations.count }

    func append(_ mutation: HabitOutboxQueue.Mutation) {
        mutations.append(mutation)
    }

    func appendAll(_ items: [HabitOutboxQueue.Mutation]) {
        mutations.append(contentsOf: items)
    }

    func takeAll() -> [HabitOutboxQueue.Mutation] {
        let result = mutations
        mutations.removeAll()
        return result
    }

    func getAll() -> [HabitOutboxQueue.Mutation] {
        mutations
    }

    func clear() {
        mutations.removeAll()
    }
}
