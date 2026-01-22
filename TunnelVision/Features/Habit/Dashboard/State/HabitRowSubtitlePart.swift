import Foundation

extension HabitRowSubtitle {
    struct Part: Equatable {
        enum Style {
            case muted
            case emphasized
        }

        let text: String
        let style: Style

        static func muted(_ text: String) -> Part {
            Part(text: text, style: .muted)
        }

        static func emphasized(_ text: String) -> Part {
            Part(text: text, style: .emphasized)
        }
    }
}

typealias HabitRowSubtitlePart = HabitRowSubtitle.Part
