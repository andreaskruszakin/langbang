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

    @State private var mainCardHeight: CGFloat = 72 // Default height to prevent layout jump
    @State private var mainCardWidth: CGFloat = 0
    
    /// Whether to show the trailing play/start button
    private var showPlayButton: Bool {
        !isFutureDay  // Show for today and past days, hide for future
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            mainCard
                .onTapGesture { onOpenDetail?() }
                .layoutPriority(1) // Ensure main card takes available space
            if showPlayButton {
                trailingPlayCard
            }
        }
        .frame(minHeight: 72) // Ensure stable minimum height on cold launch
        .onChange(of: item.id) { _, _ in
            // Reset measurement when identity changes to avoid stale heights after reload/cold launch.
            mainCardHeight = 72
            mainCardWidth = 0
        }
        // Ensure proper rendering for context menu preview (prevents clipping)
        .compositingGroup()
    }

    private var mainCard: some View {
        HStack(alignment: .top, spacing: 16) {
            Text(item.emoji)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name).font(.headline).lineLimit(1)
                headerLine
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 16.0)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading) // Ensure stable minimum height on cold launch
        .glassCard()
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { updateSizeIfNeeded(geo.size) }
                    .onChange(of: geo.size) { _, newSize in
                        updateSizeIfNeeded(newSize)
                    }
            }
        )
        .contentShape(.rect(cornerRadius: 16))
    }

    /// Trailing card size clamped to reasonable bounds (72-100)
    private var trailingCardSize: CGFloat {
        min(max(mainCardHeight, 72), 100)
    }
    
    private var trailingPlayCard: some View {
        let cardSize: CGFloat = max(mainCardHeight, 72)
        let symbolSize: CGFloat = 18
        return Button(action: { onStart?(item.id) }) {
            ZStack {
                Image(systemName: isPastDay ? "checkmark" : "play.fill")
                    .font(.system(size: symbolSize, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: cardSize, height: cardSize, alignment: .center)
            .contentShape(.rect(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .glassCardInteractive()
        .accessibilityLabel(actionAccessibilityLabel)
    }

    private var actionAccessibilityLabel: String {
        if isPastDay {
            return "Complete \(item.name)"
        }
        return "Start \(item.name)"
    }

    private func updateSizeIfNeeded(_ size: CGSize) {
        guard size.height > 0 && size.height < 200 else { return }
        guard size.width > 0 else { return }
        let newHeight = size.height
        let newWidth = size.width
        if newHeight != mainCardHeight || newWidth != mainCardWidth {
            DispatchQueue.main.async {
                mainCardHeight = newHeight
                mainCardWidth = newWidth
            }
        }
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
                Text(HabitRowDetailsFormatter.detailsText(
                    item: item,
                    showRecurrenceLabel: showRecurrenceLabel
                ))
                    .foregroundStyle(.gray)
                    .font(.footnote)
            }
        }
    }
    
    @ViewBuilder
    private func startingInPill(until startAt: Date, nowTick: Date) -> some View {
        let remaining = startAt.timeIntervalSince(nowTick)
        let text = TimeFormatters.startingIn(remaining)
        
        Text("Starting in \(text)")
            .font(.footnote)
            .foregroundStyle(.gray)
            .contentTransition(.numericText())
    }
    // Note: combine() moved to String.appending(detail:) extension in Core/Utils/String+Extensions.swift
}

#Preview("Upcoming Variants") {
    let friends5: [HabitFriend] = [
        .init(id: UUID(), name: "Ava", avatarURL: URL(string: "https://picsum.photos/seed/ava/64")),
        .init(id: UUID(), name: "Ben", avatarURL: URL(string: "https://picsum.photos/seed/ben/64")),
        .init(id: UUID(), name: "Cara", avatarURL: URL(string: "https://picsum.photos/seed/cara/64")),
        .init(id: UUID(), name: "Dan", avatarURL: URL(string: "https://picsum.photos/seed/dan/64")),
        .init(id: UUID(), name: "Eli", avatarURL: URL(string: "https://picsum.photos/seed/eli/64"))
    ]
    let now = Date()
    let sched = HabitInstance(id: UUID(), visionGroupId: nil, name: "Meditation", emoji: "??", type: .schedule, startAt: now.addingTimeInterval(60*60*2), endAt: now.addingTimeInterval(60*60*3), progress: .reps(done: 0, total: 1), completed: false, friends: friends5)
    let track = HabitInstance(id: UUID(), visionGroupId: nil, name: "Reading Pages", emoji: "??", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 0, total: 30), completed: false, friends: friends5)
    let timer = HabitInstance(id: UUID(), visionGroupId: nil, name: "Work Focus", emoji: "??", type: .timer, startAt: now.addingTimeInterval(60*30), endAt: nil, progress: .time(total: 5400, remaining: 5400), completed: false, friends: Array(friends5.prefix(2)))
    let noFriends = HabitInstance(id: UUID(), visionGroupId: nil, name: "Sleep", emoji: "??", type: .schedule, startAt: now.addingTimeInterval(60*60*8), endAt: nil, progress: .reps(done: 0, total: 1), completed: false, friends: [])

    return ZStack {
        AppBackground()
        VStack(spacing: 16) {
            HabitRowUpcomingView(item: sched, now: now)
                .padding(.horizontal, 16)
            HabitRowUpcomingView(item: track, now: now)
                .padding(.horizontal, 16)
            HabitRowUpcomingView(item: timer, now: now)
                .padding(.horizontal, 16)
            HabitRowUpcomingView(item: noFriends, now: now)
                .padding(.horizontal, 16)
        }
        .padding(.vertical, 16)
    }
    .preferredColorScheme(.dark)
}
