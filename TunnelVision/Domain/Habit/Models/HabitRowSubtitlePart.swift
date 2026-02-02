import Foundation

public struct HabitRowSubtitlePart: Equatable, Sendable {
    public enum Style: Sendable {
        case muted
        case emphasized
    }

    public let text: String
    public let style: Style

    public init(text: String, style: Style) {
        self.text = text
        self.style = style
    }

    public static func muted(_ text: String) -> HabitRowSubtitlePart {
        HabitRowSubtitlePart(text: text, style: .muted)
    }

    public static func emphasized(_ text: String) -> HabitRowSubtitlePart {
        HabitRowSubtitlePart(text: text, style: .emphasized)
    }
}
