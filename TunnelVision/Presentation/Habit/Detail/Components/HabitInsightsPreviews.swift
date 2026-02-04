import SwiftUI

#Preview("Habit Insight Cards") {
    ZStack {
        Color.black.ignoresSafeArea()
        ScrollView {
            HabitInsightsSection(display: .placeholder)
                .padding(16)
        }
    }
    .preferredColorScheme(.dark)
}

#Preview("Habit Insight Cards - Data") {
    let display = HabitInsightsDisplay(
        bestTimeWindow: BestTimeWindowDisplay(
            title: "Best time window",
            windowText: "8am - 11am",
            bars: [
                0.02, 0.02, 0.02, 0.03, 0.04, 0.05, 0.04, 0.02,
                0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00,
                0.28, 0.52, 0.68, 0.62, 0.00, 0.00, 0.00, 0.88
            ],
            highlightIndex: 18,
            summary: "Mornings are your strongest window for this habit. Blocking time here increases follow-through.",
            isPlaceholder: false,
            placeholderText: "Not enough data yet",
            placeholderDetail: "Complete this habit to start building your time profile."
        ),
        bestDay: BestDayDisplay(
            title: "Best day",
            dayText: "Friday",
            values: [1, 2, 0, 0, 5, 2, 2],
            highlightIndex: 4,
            summary: "This habit thrives when your schedule is more flexible - Fridays show your highest success rate.",
            isPlaceholder: false,
            placeholderText: "Not enough data yet",
            placeholderDetail: "Complete this habit to start discovering your pattern."
        ),
        fiveWeekCompletion: FiveWeekCompletionDisplay(
            title: "5-Week Completion",
            percentText: "100.0%",
            values: [0.92, 1.0, 0.88, 0.96, 0.94],
            highlightIndex: 1,
            summary: "Your completion rate dipped recently. Consider focusing on fewer habits.",
            isPlaceholder: false,
            placeholderText: "Not enough data yet"
        )
    )

    ZStack {
        Color.black.ignoresSafeArea()
        ScrollView {
            HabitInsightsSection(display: display)
                .padding(16)
        }
    }
    .preferredColorScheme(.dark)
}
