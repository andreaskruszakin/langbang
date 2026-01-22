import SwiftUI
import UIKit

struct HabitRowSubtitle: View {
    static let lineHeight: CGFloat = UIFont.systemFont(ofSize: 16, weight: .medium).lineHeight

    let parts: [HabitRowSubtitlePart]

    init(text: String) {
        self.parts = [HabitRowSubtitlePart.muted(text)]
    }

    init(parts: [HabitRowSubtitlePart]) {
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
