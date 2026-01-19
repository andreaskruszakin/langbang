import SwiftUI

// MARK: - HabitRowSkippedView
// Skipped habit row: single glass card with strikethrough and orange tint
struct HabitRowSkippedView: View {
    let item: HabitInstance
    var showRecurrenceLabel: Bool = true
    
    private let skippedColor = Color.orange

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Text(item.emoji)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name).font(.headline).lineLimit(1).strikethrough().foregroundStyle(.gray)
                headerLine
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 16.0)
        .padding(.horizontal, 16)
        .frame(minHeight: 72)
        .glassCard()
        // Subtle orange gradient tint for skipped state
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            skippedColor.opacity(0.0),
                            skippedColor.opacity(0.08)
                        ],
                        startPoint: .center,
                        endPoint: .bottom
                    )
                )
        )
        .contentShape(.rect(cornerRadius: 16))
        .compositingGroup()
    }

    // MARK: - Header
    private var headerLine: some View {
        HStack(spacing: 4) {
            Text(HabitRowDetailsFormatter.detailsText(
                item: item,
                showRecurrenceLabel: showRecurrenceLabel
            ))
                .foregroundStyle(.gray)
                .font(.footnote)
        }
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
