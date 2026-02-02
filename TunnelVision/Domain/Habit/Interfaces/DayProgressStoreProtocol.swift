import Foundation

/// Protocol for a mutable store of per-day completion stats.
/// Used by the calendar gauge to display historical progress.
@MainActor
public protocol DayProgressStoreProtocol: AnyObject, Sendable {
    func update(progresses: [DayProgress])
    func upsert(_ progress: DayProgress)
    func fraction(for dayKey: String) -> Double
    func progress(for dayKey: String) -> DayProgress?
    func reset()
}
