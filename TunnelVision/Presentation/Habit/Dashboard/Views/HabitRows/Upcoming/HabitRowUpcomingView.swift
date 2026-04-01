import SwiftUI

// MARK: - HabitRowUpcomingView
// Upcoming habit row: single main card + trailing play card; no progress bar
struct HabitRowUpcomingView: View {
    let item: HabitInstance
    let now: Date
    var showRecurrenceLabel: Bool = true
    var onStart: ((UUID) -> Void)? = nil
    var onOpenDetail: (() -> Void)? = nil
    var isPastDay: Bool = false
    var isFutureDay: Bool = false  // Hide play button for future days
    var visionGlowColor: Color? = nil
    
    let shieldRepository: ShieldRepositoryProtocol
    
    /// Whether to show the trailing play/start button
    private var showPlayButton: Bool {
        !isFutureDay  // Show for today and past days, hide for future
    }

    private let style: HabitRowStyle = .normal

    var body: some View {
        HabitRowCard(
            emoji: item.emoji,
            showsTrailing: showPlayButton,
            accentColor: visionGlowColor,
            title: {
                HabitRowTitle(text: item.name, color: style.titleColor)
            },
            subtitle: {
                headerLine
            },
            trailing: {
                trailingPlayCard
            }
        )
        .onTapGesture { onOpenDetail?() }
        .accessibilityAddTraits(.isButton)
        .layoutPriority(1) // Ensure main card takes available space
        .frame(minHeight: 72) // Ensure stable minimum height on cold launch
        // Ensure proper rendering for context menu preview (prevents clipping)
        .compositingGroup()
    }

    /// Trailing action size
    private let trailingCardSize: CGFloat = HabitRowTokens.actionSize
    
    private var trailingPlayCard: some View {
        let cardSize = trailingCardSize
        let symbolSize: CGFloat = 18
        let style: HabitRowActionStyle = isPastDay ? .complete : .start
        return HabitRowActionButton(
            style: style,
            size: cardSize,
            symbolSize: symbolSize,
            accessibilityLabel: actionAccessibilityLabel
        ) {
            onStart?(item.id)
        }
    }

    private var actionAccessibilityLabel: String {
        if isPastDay {
            return "Complete \(item.name)"
        }
        return "Start \(item.name)"
    }

}

// MARK: - Header and helpers
extension HabitRowUpcomingView {
    // MARK: - Header
    private var headerLine: some View {
        HStack(spacing: 8) {
            // For scheduled habits on TODAY that haven't started yet, show "Starting in" countdown
            // For FUTURE days, show the actual time range (e.g., "9:00 - 17:00")
            if item.type == .schedule, let startAt = item.startAt, now < startAt, !isFutureDay {
                startingInPill(until: startAt, nowTick: now)
            } else {
                // Details text (e.g., "Daily, 9:00 - 17:00" or "Daily, 4h")
                let dayKey = now.tv_dayKey()
                let wasReset = shieldRepository.wasResetToday(habitId: item.id, dayKey: dayKey)
                HabitRowSubtitle(parts: HabitRowDetailsFormatter.subtitleParts(
                    item: item,
                    showRecurrenceLabel: showRecurrenceLabel,
                    dayKey: dayKey,
                    wasResetToday: wasReset
                ))
            }
        }
    }
    
    @ViewBuilder
    private func startingInPill(until startAt: Date, nowTick: Date) -> some View {
        let remaining = startAt.timeIntervalSince(nowTick)
        let text = TimeFormatters.startingIn(remaining)
        
        HabitRowSubtitle(parts: [.muted("Starting in \(text)")])
            .contentTransition(.numericText())
    }
    // Note: combine() moved to String.appending(detail:) extension in Core/Utils/String+Extensions.swift
}

#Preview("Upcoming Variants") {
    let factory = MockAppContainer()
    let friends5: [HabitFriend] = [
        .init(id: UUID(), name: "Ava", avatarURL: URL(string: "https://picsum.photos/seed/ava/64")),
        .init(id: UUID(), name: "Ben", avatarURL: URL(string: "https://picsum.photos/seed/ben/64")),
        .init(id: UUID(), name: "Cara", avatarURL: URL(string: "https://picsum.photos/seed/cara/64")),
        .init(id: UUID(), name: "Dan", avatarURL: URL(string: "https://picsum.photos/seed/dan/64")),
        .init(id: UUID(), name: "Eli", avatarURL: URL(string: "https://picsum.photos/seed/eli/64"))
    ]
    let now = Date.now
    let sched = HabitInstance(id: UUID(), visionGroupId: nil, name: "Meditation", emoji: "🧘", type: .schedule, startAt: now.addingTimeInterval(60*60*2), endAt: now.addingTimeInterval(60*60*3), progress: .reps(done: 0, total: 1), completed: false, friends: friends5)
    let track = HabitInstance(id: UUID(), visionGroupId: nil, name: "Reading Pages", emoji: "📚", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 0, total: 30), completed: false, friends: friends5)
    let timer = HabitInstance(id: UUID(), visionGroupId: nil, name: "Work Focus", emoji: "💻", type: .timer, startAt: now.addingTimeInterval(60*30), endAt: nil, progress: .time(total: 5400, remaining: 5400), completed: false, friends: Array(friends5.prefix(2)))
    let noFriends = HabitInstance(id: UUID(), visionGroupId: nil, name: "Sleep", emoji: "🛌", type: .schedule, startAt: now.addingTimeInterval(60*60*8), endAt: nil, progress: .reps(done: 0, total: 1), completed: false, friends: [])

    ZStack {
        AppBackground()
        VStack(spacing: 16) {
            HabitRowUpcomingView(item: sched, now: now, shieldRepository: factory.system.shieldRepository)
                .padding(.horizontal, 16)
            HabitRowUpcomingView(item: track, now: now, shieldRepository: factory.system.shieldRepository)
                .padding(.horizontal, 16)
            HabitRowUpcomingView(item: timer, now: now, shieldRepository: factory.system.shieldRepository)
                .padding(.horizontal, 16)
            HabitRowUpcomingView(item: noFriends, now: now, shieldRepository: factory.system.shieldRepository)
                .padding(.horizontal, 16)
        }
        .padding(.vertical, 16)
    }
    .preferredColorScheme(.dark)
}
