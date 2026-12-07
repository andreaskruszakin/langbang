import SwiftUI

struct HabitBuddyUpCard: View {
    let display: HabitBuddyUpDisplay

    private let accent = DSColors.buddyGreen

    var body: some View {
        InsightCardContainer(
            gradient: LinearGradient(
                colors: [
                    DSColors.gray10,
                    DSColors.gray07,
                    DSColors.gray05
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text(display.title)
                    .font(.system(.footnote, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.45))

                if let headline = display.headline {
                    Text(headline)
                        .font(.system(.title2, weight: .bold))
                        .foregroundStyle(.white)
                }

                HabitBuddyWeekGrid(display: display, accent: accent)

                Text(display.summary)
                    .font(.system(.footnote, weight: .regular))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(2)
            }
        }
    }
}

// MARK: - Preview

#Preview("Buddy Up Card") {
    let display = HabitBuddyUpDisplay(
        title: "Buddy up",
        headline: "3/14 this week",
        weekdaySymbols: ["M", "T", "W", "T", "F", "S", "S"],
        highlightIndex: 4,
        rows: [
            HabitBuddyUpRowDisplay(
                id: UUID(),
                name: "You",
                avatarText: "🔥",
                avatarURL: nil,
                isCurrentUser: true,
                dayStates: [.completed, .empty, .completed, .empty, .completed, .empty, .empty]
            ),
            HabitBuddyUpRowDisplay(
                id: UUID(),
                name: "Olim",
                avatarText: "O",
                avatarURL: nil,
                isCurrentUser: false,
                dayStates: [.empty, .empty, .empty, .empty, .pending, .empty, .empty]
            )
        ],
        summary: "Complete today to keep your shared streak moving."
    )

    ZStack {
        Color.black.ignoresSafeArea()
        HabitBuddyUpCard(display: display)
            .padding(16)
    }
    .preferredColorScheme(.dark)
    .environment(AvatarStore())
    .environment(ImageCache())
}
