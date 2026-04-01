import SwiftUI

// MARK: - HabitRowCompletedView
// Completed habit row: single glass card (no trailing card, no progress background)
struct HabitRowCompletedView: View {
    let item: HabitInstance
    var showRecurrenceLabel: Bool = true
    var visionGlowColor: Color? = nil
    let shieldRepository: ShieldRepositoryProtocol
    private let style: HabitRowStyle = .completed

    var body: some View {
        HabitRowCard(
            emoji: item.emoji,
            accentColor: visionGlowColor,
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
        // Ensure proper rendering for context menu preview (prevents clipping)
        .compositingGroup()
    }

    // MARK: - Header
    private var headerLine: some View {
        let dayKey = Date.now.tv_dayKey()
        let wasReset = shieldRepository.wasResetToday(habitId: item.id, dayKey: dayKey)
        return HabitRowSubtitle(parts: HabitRowDetailsFormatter.subtitleParts(
            item: item,
            showRecurrenceLabel: showRecurrenceLabel,
            dayKey: dayKey,
            wasResetToday: wasReset
        ))
    }
    // Note: combine() moved to String.appending(detail:) extension in Core/Utils/String+Extensions.swift
}

// MARK: - Preview
#Preview("Completed Variants") {
    let factory = MockAppContainer()
    let friends5: [HabitFriend] = [
        .init(id: UUID(), name: "Ava", avatarURL: URL(string: "https://picsum.photos/seed/ava/64")),
        .init(id: UUID(), name: "Ben", avatarURL: URL(string: "https://picsum.photos/seed/ben/64")),
        .init(id: UUID(), name: "Cara", avatarURL: URL(string: "https://picsum.photos/seed/cara/64")),
        .init(id: UUID(), name: "Dan", avatarURL: URL(string: "https://picsum.photos/seed/dan/64")),
        .init(id: UUID(), name: "Eli", avatarURL: URL(string: "https://picsum.photos/seed/eli/64"))
    ]
    let sched = HabitInstance(id: UUID(), visionGroupId: nil, name: "Gym", emoji: "🏋️‍♂️", type: .schedule, startAt: Date.now, endAt: Date.now.addingTimeInterval(7200), progress: .reps(done: 1, total: 1), completed: true, friends: friends5)
    let track = HabitInstance(id: UUID(), visionGroupId: nil, name: "Read", emoji: "📚", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 30, total: 30), completed: true, friends: friends5)
    let timer = HabitInstance(id: UUID(), visionGroupId: nil, name: "Work", emoji: "💻", type: .timer, startAt: nil, endAt: nil, progress: .time(total: 5400, remaining: 0), completed: true, friends: Array(friends5.prefix(2)))
    let noFriends = HabitInstance(id: UUID(), visionGroupId: nil, name: "Meditate", emoji: "🧘", type: .timer, startAt: nil, endAt: nil, progress: .time(total: 1800, remaining: 0), completed: true, friends: [])

    ZStack {
        AppBackground()
        VStack(spacing: 16) {
            HabitRowCompletedView(item: sched, shieldRepository: factory.system.shieldRepository).padding(.horizontal, 16)
            HabitRowCompletedView(item: track, shieldRepository: factory.system.shieldRepository).padding(.horizontal, 16)
            HabitRowCompletedView(item: timer, shieldRepository: factory.system.shieldRepository).padding(.horizontal, 16)
            HabitRowCompletedView(item: noFriends, shieldRepository: factory.system.shieldRepository).padding(.horizontal, 16)
        }
        .padding(.vertical, 16)
    }
    .preferredColorScheme(.dark)
}
