import SwiftUI

struct HabitRowLeadingIcon: View {
    let emoji: String
    let opacity: Double

    init(emoji: String, opacity: Double = 1.0) {
        self.emoji = emoji
        self.opacity = opacity
    }

    var body: some View {
        Text(verbatim: resolvedEmoji)
            .font(.system(size: HabitRowTokens.emojiSize))
            .frame(width: 28, height: 28, alignment: .center)
            .lineLimit(1)
            .fixedSize()
            .opacity(opacity)
            .accessibilityHidden(true)
    }

    private var resolvedEmoji: String {
        let trimmed = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "🔥" : trimmed
    }
}
