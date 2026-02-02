import Foundation

public enum HabitRowActionStyle: Equatable, Sendable {
    case complete
    case add
    case start
    case progressComplete(Double)
    case progressAdd(Double)

    public var symbolName: String {
        switch self {
        case .complete, .progressComplete:
            return "checkmark"
        case .add, .progressAdd:
            return "plus"
        case .start:
            return "play.fill"
        }
    }

    public var progress: Double? {
        switch self {
        case .progressComplete(let value), .progressAdd(let value):
            return max(0, min(1, value))
        default:
            return nil
        }
    }

    public var baseRingStyle: HabitRowActionRingBaseStyle {
        if progress != nil { return .solid }
        return .dashed
    }
}