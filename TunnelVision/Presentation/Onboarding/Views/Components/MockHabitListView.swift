import SwiftUI

struct MockHabitListView: View {
    @State private var animatedRows: Int = 0

    private let mockRows: [MockHabitRowModel] = [
        MockHabitRowModel(
            emoji: "💧",
            title: "Drink water",
            subtitleParts: [
                .emphasized("4"),
                .muted("/8"),
                .muted(" times")
            ],
            actionStyle: .progressAdd(0.5),
            accessibilityLabel: "Add progress for Drink water"
        ),
        MockHabitRowModel(
            emoji: "📝",
            title: "Journal",
            subtitleParts: [
                .muted("Remaining "),
                .emphasized("13:37")
            ],
            actionStyle: .progressComplete(0.3),
            accessibilityLabel: "Complete Journal"
        ),
        MockHabitRowModel(
            emoji: "🏃",
            title: "Exercise",
            subtitleParts: [
                .muted("18:00 - 19:00")
            ],
            actionStyle: .start,
            accessibilityLabel: "Start Exercise"
        ),
        MockHabitRowModel(
            emoji: "🤬",
            title: "Don't swear",
            subtitleParts: [],
            actionStyle: .complete,
            accessibilityLabel: "Complete Don't swear"
        )
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 16) {
                ForEach(Array(mockRows.enumerated()), id: \.element.id) { index, row in
                    MockHabitRowView(row: row)
                        .opacity(animatedRows >= index + 1 ? 1 : 0)
                        .scaleEffect(animatedRows >= index + 1 ? 1 : 0.95)
                        .offset(y: animatedRows >= index + 1 ? 0 : 10)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)

            LinearGradient(
                colors: [.black.opacity(0), .black.opacity(0.8), .black],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 120)
            .allowsHitTesting(false)
        }
        .onAppear {
            animateRows()
        }
    }

    private func animateRows() {
        for i in 1...mockRows.count {
            let delay = Double(i) * 0.12
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(delay))
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                    animatedRows = i
                }
            }
        }
    }
}

// MARK: - Mock Habit Row Helper

private struct MockHabitRowModel: Identifiable {
    let id = UUID()
    let emoji: String
    let title: String
    let subtitleParts: [HabitRowSubtitlePart]
    let actionStyle: HabitRowActionStyle
    let accessibilityLabel: String
}

private struct MockHabitRowView: View {
    let row: MockHabitRowModel

    var body: some View {
        HabitRowCard(
            emoji: row.emoji,
            showsTrailing: true,
            cardStyle: .glassInteractive,
            title: {
                HabitRowTitle(text: row.title, color: .white)
            },
            subtitle: {
                subtitleView
            },
            trailing: {
                HabitRowActionButton(
                    style: row.actionStyle,
                    accessibilityLabel: row.accessibilityLabel,
                    onTap: {}
                )
            }
        )
    }

    @ViewBuilder
    private var subtitleView: some View {
        if row.subtitleParts.isEmpty {
            EmptyView()
        } else {
            HabitRowSubtitle(parts: row.subtitleParts)
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        MockHabitListView()
            .padding()
    }
}
