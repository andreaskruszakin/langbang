import SwiftUI

struct HabitRowSubtitle: View {
    typealias Part = HabitRowSubtitlePart

    static let lineHeight: CGFloat = 20 // Fixed height to remove UIKit dependency

    let parts: [Part]

    init(text: String) {
        self.parts = [Part.muted(text)]
    }

    init(parts: [Part]) {
        self.parts = parts.filter { !$0.text.isEmpty }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                Text(part.text)
                    .font(.system(size: 16, weight: part.style == .emphasized ? .bold : .medium))
                    .foregroundStyle(part.style == .emphasized ? .white : .gray)
                    .contentTransition(.numericText())
            }
        }
        .frame(minHeight: Self.lineHeight, alignment: .leading)
        // A logged glass rolls from 4 to 5 instead of swapping.
        .animation(.snappy, value: parts)
    }
}
