import SwiftUI

/// Renders the "Now / Upcoming" combined section.
struct HabitsInProgressSection: View {
    let items: [HabitInstance]
    let nowIds: Set<UUID>
    let isPastDay: Bool
    let isFutureDay: Bool
    let streakCount: Int
    let onTrackProgress: (UUID, Double) -> Void
    let onComplete: (UUID) -> Void
    let onStart: (UUID) -> Void
    let onOpenDetail: (HabitInstance) -> Void
    let contextMenu: (HabitInstance) -> HabitContextMenu

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(items) { item in
                if nowIds.contains(item.id) {
                    HabitRowNowView(
                        item: item,
                        showNowHeader: true,
                        streakCount: streakCount,
                        onTrackProgressCommit: { id, ratio in
                            onTrackProgress(id, ratio)
                        },
                        onComplete: { id in
                            onComplete(id)
                        },
                        onOpenDetail: { onOpenDetail(item) },
                        isPastDay: isPastDay
                    )
                    .padding(.horizontal, 16)
                    .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .contextMenu { contextMenu(item) }
                } else {
                    HabitRowUpcomingView(
                        item: item,
                        onStart: { id in
                            if isPastDay {
                                onComplete(id)
                            } else {
                                onStart(id)
                            }
                        },
                        onOpenDetail: { onOpenDetail(item) },
                        isPastDay: isPastDay,
                        isFutureDay: isFutureDay
                    )
                    .padding(.horizontal, 16)
                    .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .contextMenu { contextMenu(item) }
                }
            }
        }
    }
}

/// Renders the completed section with collapsible header.
struct HabitsCompletedSection: View {
    let title: String
    let items: [HabitInstance]
    @Binding var isExpanded: Bool
    let onOpenDetail: (HabitInstance) -> Void
    let contextMenu: (HabitInstance) -> HabitContextMenu

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.easeInOut(duration: 0.25)) { isExpanded.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Text(title.uppercased())
                        .font(.footnote)
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)

            if isExpanded {
                ForEach(items) { item in
                    HabitRowCompletedView(item: item)
                        .padding(.horizontal, 16)
                        .contentShape(Rectangle())
                        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .simultaneousGesture(TapGesture().onEnded { onOpenDetail(item) })
                        .contextMenu { contextMenu(item) }
                }
            }
        }
    }
}

#Preview("Sections") {
    let now = HabitInstance(
        id: UUID(),
        visionGroupId: nil,
        name: "Drink Water",
        emoji: "💧",
        type: .track,
        startAt: nil,
        endAt: nil,
        progress: .reps(done: 4, total: 8),
        completed: false,
        friends: []
    )
    let upcoming = HabitInstance(
        id: UUID(),
        visionGroupId: nil,
        name: "Meditate",
        emoji: "🧘",
        type: .schedule,
        startAt: Date().addingTimeInterval(3600),
        endAt: Date().addingTimeInterval(7200),
        progress: .time(total: 3600, remaining: 3600),
        completed: false,
        friends: []
    )
    let completed = HabitInstance(
        id: UUID(),
        visionGroupId: nil,
        name: "Read",
        emoji: "📚",
        type: .schedule,
        startAt: Date().addingTimeInterval(-7200),
        endAt: Date().addingTimeInterval(-3600),
        progress: .reps(done: 1, total: 1),
        completed: true,
        friends: []
    )
    return ScrollView {
        HabitsInProgressSection(
            items: [now, upcoming],
            nowIds: [now.id],
            isPastDay: false,
            isFutureDay: false,
            streakCount: 5,
            onTrackProgress: { _, _ in },
            onComplete: { _ in },
            onStart: { _ in },
            onOpenDetail: { _ in },
            contextMenu: { _ in HabitContextMenu(onEdit: {}, onDelete: {}) }
        )
        HabitsCompletedSection(
            title: "Completed",
            items: [completed],
            isExpanded: .constant(true),
            onOpenDetail: { _ in },
            contextMenu: { _ in HabitContextMenu(onEdit: {}, onDelete: {}) }
        )
    }
    .preferredColorScheme(.dark)
}
