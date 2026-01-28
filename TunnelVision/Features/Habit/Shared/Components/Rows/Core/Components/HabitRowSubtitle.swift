import SwiftUI
import UIKit

struct HabitRowSubtitle: View {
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

    static let lineHeight: CGFloat = UIFont.systemFont(ofSize: 16, weight: .medium).lineHeight

    let parts: [HabitRowSubtitle.Part]

    init(text: String) {
        self.parts = [HabitRowSubtitle.Part.muted(text)]
    }

    init(parts: [HabitRowSubtitle.Part]) {
        self.parts = parts.filter { !$0.text.isEmpty }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                Text(part.text)
                    .font(.system(size: 16, weight: part.style == .emphasized ? .bold : .medium))
                    .foregroundStyle(part.style == .emphasized ? .white : .gray)
            }
        }
        .frame(minHeight: Self.lineHeight, alignment: .leading)
    }
}
