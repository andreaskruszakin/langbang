import Foundation
import Observation

/// Mutable store of per-day completion stats used by the calendar gauge.
@MainActor
@Observable
final class DayProgressStore: DayProgressStoreProtocol, @unchecked Sendable {
    private var storage: [String: DayProgress] = [:]

    func update(progresses: [DayProgress]) {
        var next = storage
        for progress in progresses {
            next[progress.dayKey] = progress
        }
        storage = next
    }

    func upsert(_ progress: DayProgress) {
        storage[progress.dayKey] = progress
    }

    func fraction(for dayKey: String) -> Double {
        storage[dayKey]?.fraction ?? 0
    }

    func progress(for dayKey: String) -> DayProgress? {
        storage[dayKey]
    }

    func reset() {
        storage = [:]
    }

    #if DEBUG
    func logDebugSnapshot(prefix: String) {
        print("[GaugeStore] \(prefix) -> \(storage.values.map { "\($0.dayKey)=\(String(format: "%.2f", $0.fraction))" }.joined(separator: ", "))")
    }
    #endif
}

