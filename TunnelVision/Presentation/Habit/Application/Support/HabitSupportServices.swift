import Foundation
import Combine

// MARK: - Day key

/// Computes day keys with optional timezone context.
protocol DayKeyProviderType {
    func dayKey(for date: Date, timeZone: TimeZone?) -> String
}

struct DayKeyProvider: DayKeyProviderType {
    func dayKey(for date: Date, timeZone: TimeZone? = nil) -> String {
        date.tv_dayKey(timeZone: timeZone)
    }
}

// MARK: - Events

enum HabitEvent {
    case created
    case updated(UUID?)  // habitId if available
    case started(UUID?)  // habitId if available - for starting a habit (not toggle)
    case skipped(UUID?)  // habitId if available
    case undone(UUID?)   // habitId if available - for undo completed/skipped
    case progressUpdated(habitId: UUID, progress: HabitProgress, completed: Bool)
    case deleted(UUID?)
    case autoCompleted
    case breakStateChanged(UUID?)
    case visionUpdated(UUID?)
}

protocol HabitEventsBusType {
    var events: AnyPublisher<HabitEvent, Never> { get }
    func send(_ event: HabitEvent)
}

final class HabitEventsBus: HabitEventsBusType {
    private let subject = PassthroughSubject<HabitEvent, Never>()
    let events: AnyPublisher<HabitEvent, Never>

    init() {
        events = subject.eraseToAnyPublisher()
    }

    func send(_ event: HabitEvent) {
        subject.send(event)
    }
}

protocol AuthResetSignaling {
    var resetRequests: AnyPublisher<Void, Never> { get }
    func requestReset()
}

final class AuthResetSignal: AuthResetSignaling {
    private let subject = PassthroughSubject<Void, Never>()
    let resetRequests: AnyPublisher<Void, Never>

    init() {
        resetRequests = subject.eraseToAnyPublisher()
    }

    func requestReset() {
        subject.send(())
    }
}

// MARK: - Reload scheduling

protocol HabitReloadSchedulerType {
    func enqueueMutationReload(_ load: @escaping @MainActor () async -> Void)
}

final class HabitReloadScheduler: HabitReloadSchedulerType {
    private var mutationReload: Task<Void, Never>?

    func enqueueMutationReload(_ load: @escaping @MainActor () async -> Void) {
        mutationReload?.cancel()
        mutationReload = Task {
            try? await Task.sleep(for: .milliseconds(150))
            await load()
        }
    }
}

// MARK: - Widget setup presentation

protocol WidgetSetupPresentationStoreType {
    func consumePresentationRequest(for userId: UUID) -> Bool
}

final class UserDefaultsWidgetSetupPresentationStore: WidgetSetupPresentationStoreType {
    private let defaults: UserDefaults
    private let keyPrefix: String

    init(
        defaults: UserDefaults = .standard,
        keyPrefix: String = "widget_setup_sheet_presented"
    ) {
        self.defaults = defaults
        self.keyPrefix = keyPrefix
    }

    func consumePresentationRequest(for userId: UUID) -> Bool {
        let storageKey = "\(keyPrefix).\(userId.uuidString)"
        guard defaults.bool(forKey: storageKey) == false else {
            return false
        }

        defaults.set(true, forKey: storageKey)
        return true
    }
}

// MARK: - Ticker

protocol HabitTickerType {
    func start(interval: Duration, tick: @escaping @MainActor () -> Void)
    func stop()
}

final class HabitTicker: HabitTickerType {
    private var task: Task<Void, Never>?

    func start(interval: Duration, tick: @escaping @MainActor () -> Void) {
        task?.cancel()
        task = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                if Task.isCancelled { break }
                await tick()
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    /// A ticker dropped without `stop()` would otherwise wake every interval until the app quits.
    deinit {
        task?.cancel()
    }
}
