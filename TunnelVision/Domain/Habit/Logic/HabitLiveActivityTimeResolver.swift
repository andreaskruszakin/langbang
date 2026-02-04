import Foundation

public struct HabitLiveActivityTimeResolver: Sendable {
    public init() {}

    public func resolve(for instance: HabitInstance) -> (start: Date, end: Date)? {
        guard !instance.completed, !instance.skipped else { return nil }
        guard let startAt = instance.startAt else { return nil }

        switch instance.type {
        case .timer:
            guard case .time(let total, _) = instance.progress else { return nil }
            let endAt = startAt.addingTimeInterval(total)
            guard endAt > startAt else { return nil }
            return (startAt, endAt)
        case .schedule:
            guard let endAt = instance.endAt, endAt > startAt else { return nil }
            return (startAt, endAt)
        case .track:
            return nil
        }
    }
}
