import SwiftUI

// MARK: - HabitRowCompletedView
// Completed habit row: single glass card (no trailing card, no progress background)
struct HabitRowCompletedView: View {
    let item: HabitInstance
    var showRecurrenceLabel: Bool = true
    
    private let completedColor = Color(red: 0.64527, green: 0.98864, blue: 0.78765)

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
        .frame(minHeight: 72) // Ensure stable minimum height on cold launch
        .glassCard()
        // Subtle green gradient tint for completed state
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            completedColor.opacity(0.0),
                            completedColor.opacity(0.1)
                        ],
                        startPoint: .center,
                        endPoint: .bottom
                    )
                )
        )
        .contentShape(.rect(cornerRadius: 16))
        // Ensure proper rendering for context menu preview (prevents clipping)
        .compositingGroup()
    }

    // MARK: - Header
    private var headerLine: some View {
        HStack(spacing: 4) {
            // Details text (e.g., "Daily, 4h" or "4h" when recurrence is hidden)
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

// MARK: - Preview
#Preview("Completed Variants") {
    let friends5: [HabitFriend] = [
        .init(id: UUID(), name: "Ava", avatarURL: URL(string: "https://picsum.photos/seed/ava/64")),
        .init(id: UUID(), name: "Ben", avatarURL: URL(string: "https://picsum.photos/seed/ben/64")),
        .init(id: UUID(), name: "Cara", avatarURL: URL(string: "https://picsum.photos/seed/cara/64")),
        .init(id: UUID(), name: "Dan", avatarURL: URL(string: "https://picsum.photos/seed/dan/64")),
        .init(id: UUID(), name: "Eli", avatarURL: URL(string: "https://picsum.photos/seed/eli/64"))
    ]
    let sched = HabitInstance(id: UUID(), visionGroupId: nil, name: "Gym", emoji: "🏋️‍♂️", type: .schedule, startAt: Date(), endAt: Date().addingTimeInterval(7200), progress: .reps(done: 1, total: 1), completed: true, friends: friends5)
    let track = HabitInstance(id: UUID(), visionGroupId: nil, name: "Read", emoji: "📚", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 30, total: 30), completed: true, friends: friends5)
    let timer = HabitInstance(id: UUID(), visionGroupId: nil, name: "Work", emoji: "💻", type: .timer, startAt: nil, endAt: nil, progress: .time(total: 5400, remaining: 0), completed: true, friends: Array(friends5.prefix(2)))
    let noFriends = HabitInstance(id: UUID(), visionGroupId: nil, name: "Meditate", emoji: "🧘", type: .timer, startAt: nil, endAt: nil, progress: .time(total: 1800, remaining: 0), completed: true, friends: [])

    return ZStack {
        AppBackground()
        VStack(spacing: 16) {
            HabitRowCompletedView(item: sched).padding(.horizontal, 16)
            HabitRowCompletedView(item: track).padding(.horizontal, 16)
            HabitRowCompletedView(item: timer).padding(.horizontal, 16)
            HabitRowCompletedView(item: noFriends).padding(.horizontal, 16)
        }
        .padding(.vertical, 16)
    }
    .preferredColorScheme(.dark)
}
