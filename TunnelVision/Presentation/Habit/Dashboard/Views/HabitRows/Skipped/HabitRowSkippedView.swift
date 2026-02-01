import SwiftUI

// MARK: - HabitRowSkippedView
// Skipped habit row: single glass card with strikethrough and orange tint
struct HabitRowSkippedView: View {
    let item: HabitInstance
    var showRecurrenceLabel: Bool = true
    @Environment(\.appDependencies) private var deps
    private let style: HabitRowStyle = .skipped

    var body: some View {
        HabitRowCard(
            emoji: item.emoji,
            title: {
                HabitRowTitle(text: item.name, color: style.titleColor, isStrikethrough: style.isStrikethrough)
            },
            subtitle: {
                headerLine
            },
            backgroundOverlay: {
                style.backgroundOverlay
            }
        )
        .compositingGroup()
    }

    // MARK: - Header
    private var headerLine: some View {
        let dayKey = Date().tv_dayKey()
        let wasReset = deps.shieldRepository.wasResetToday(habitId: item.id, dayKey: dayKey)
        return HabitRowSubtitle(parts: HabitRowDetailsFormatter.subtitleParts(
            item: item,
            showRecurrenceLabel: showRecurrenceLabel,
            dayKey: dayKey,
            wasResetToday: wasReset
        ))
    }
    // Note: combine() moved to String.appending(detail:) extension in Core/Utils/String+Extensions.swift
}

#Preview("Skipped Variants") {
    let sched = HabitInstance(id: UUID(), visionGroupId: nil, name: "Gym", emoji: "🏋️‍♂️", type: .schedule, startAt: Date(), endAt: Date().addingTimeInterval(7200), progress: .reps(done: 0, total: 1), completed: false, skipped: true, friends: [])
    let track = HabitInstance(id: UUID(), visionGroupId: nil, name: "Read", emoji: "📚", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 0, total: 30), completed: false, skipped: true, friends: [])

    return ZStack {
        AppBackground()
        VStack(spacing: 16) {
            HabitRowSkippedView(item: sched).padding(.horizontal, 16)
            HabitRowSkippedView(item: track).padding(.horizontal, 16)
        }
        .padding(.vertical, 16)
    }
    .preferredColorScheme(.dark)
}
