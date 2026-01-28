import SwiftUI

struct LeaderboardSegmentControl: View {
    let metric: LeaderboardMetric
    let onChange: (LeaderboardMetric) -> Void

    var body: some View {
        StyledSegmentedPicker(
            selection: .init(
                get: { metric },
                set: { onChange($0) }
            ),
            items: LeaderboardMetric.allCases,
            titleMapper: { $0.title },
            height: 44,
            backgroundColor: .white.opacity(0.08),
            selectedTintColor: .white.opacity(0.16),
            normalForegroundColor: .gray
        )
    }
}

#Preview { LeaderboardSegmentControl(metric: .streaks, onChange: { _ in }).preferredColorScheme(.dark) }
