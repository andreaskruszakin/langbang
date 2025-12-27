import SwiftUI
import Combine

// MARK: - HabitRowUpcomingView
// Upcoming habit row: single main card + trailing play card; no progress bar
struct HabitRowUpcomingView: View {
    let item: HabitInstance
    var showRecurrenceLabel: Bool = true
    var onStart: ((UUID) -> Void)? = nil
    var onOpenDetail: (() -> Void)? = nil
    var isPastDay: Bool = false
    var isFutureDay: Bool = false  // Hide play button for future days

    @State private var mainCardHeight: CGFloat = 72 // Default height to prevent layout jump
    @State private var mainCardWidth: CGFloat = 0
    
    // Timer for "Starting in" countdown
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    @State private var nowTick: Date = Date()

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
        // Ticking for "Starting in" countdown on scheduled habits (only for today, not future days)
        .onReceive(timer) { now in
            guard !isFutureDay else { return } // No countdown needed for future days
            if item.type == .schedule, let startAt = item.startAt, now < startAt {
                nowTick = now
            }
        }
        .onAppear { nowTick = Date() }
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
        .modifier(MainCardGlass())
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
        .modifier(TrailingCardGlass())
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
            if item.type == .schedule, let startAt = item.startAt, nowTick < startAt, !isFutureDay {
                startingInPill(until: startAt)
            } else {
                // Details text (e.g., "Daily, 9:00 - 17:00" or "Daily, 4h")
                Text(detailsText)
                    .foregroundStyle(.gray)
                    .font(.footnote)
            }
        }
    }
    
    @ViewBuilder
    private func startingInPill(until startAt: Date) -> some View {
        let remaining = startAt.timeIntervalSince(nowTick)
        let text = formatStartingIn(remaining)
        
        Text("Starting in \(text)")
            .font(.footnote)
            .foregroundStyle(.gray)
            .contentTransition(.numericText())
    }
    
    private func formatStartingIn(_ seconds: TimeInterval) -> String {
        guard seconds > 0 else { return "0m" }
        let t = Int(seconds)
        let h = t / 3600
        let m = (t % 3600) / 60
        if h > 0 {
            return m > 0 ? "\(h)h \(m)m" : "\(h)h"
        }
        return "\(m)m"
    }
    
    /// Details text showing frequency and duration/time (e.g., "Daily, 4h" or "4h" when recurrence is hidden)
    private var detailsText: String {
        let prefix = showRecurrenceLabel ? item.frequencyLabel : ""
        switch item.type {
        case .schedule:
            if let s = item.startAt, let e = item.endAt {
                // Check if habit was reset - show duration instead of schedule times
                let dayKey = Date().tv_dayKey()
                if HabitResetStateTracker.wasResetToday(habitId: item.id, dayKey: dayKey) {
                    let duration = e.timeIntervalSince(s)
                    return combine(prefix, prettyHM(duration))
                }
                
                let f = DateFormatter()
                f.locale = Locale(identifier: "en_US_POSIX")
                f.dateFormat = "H:mm"
                return combine(prefix, "\(f.string(from: s)) – \(f.string(from: e))")
            }
            return prefix
        case .track:
            if case .reps(let done, let total) = item.progress, total > 1 {
                // Only show progress if there's a real goal (total > 1)
                return combine(prefix, "\(done)/\(total)")
            }
            return prefix
        case .timer:
            if case .time(let total, _) = item.progress {
                return combine(prefix, prettyHM(total))
            }
            return prefix
        }
    }

    private func prettyHM(_ seconds: TimeInterval) -> String {
        let t = Int(seconds)
        let h = t / 3600
        let m = (t % 3600) / 60
        if h > 0 {
            return m > 0 ? "\(h)h \(m)m" : "\(h)h"
        }
        return "\(m)m"
    }
    
    private func combine(_ prefix: String, _ detail: String?) -> String {
        guard let detail, !detail.isEmpty else { return prefix }
        return prefix.isEmpty ? detail : "\(prefix), \(detail)"
    }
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
    let sched = HabitInstance(id: UUID(), visionGroupId: nil, name: "Meditation", emoji: "🧘", type: .schedule, startAt: now.addingTimeInterval(60*60*2), endAt: now.addingTimeInterval(60*60*3), progress: .reps(done: 0, total: 1), completed: false, friends: friends5)
    let track = HabitInstance(id: UUID(), visionGroupId: nil, name: "Reading Pages", emoji: "📕", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 0, total: 30), completed: false, friends: friends5)
    let timer = HabitInstance(id: UUID(), visionGroupId: nil, name: "Work Focus", emoji: "💻", type: .timer, startAt: now.addingTimeInterval(60*30), endAt: nil, progress: .time(total: 5400, remaining: 5400), completed: false, friends: Array(friends5.prefix(2)))
    let noFriends = HabitInstance(id: UUID(), visionGroupId: nil, name: "Sleep", emoji: "😴", type: .schedule, startAt: now.addingTimeInterval(60*60*8), endAt: nil, progress: .reps(done: 0, total: 1), completed: false, friends: [])

    return ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 16) {
            HabitRowUpcomingView(item: sched)
                .padding(.horizontal, 16)
            HabitRowUpcomingView(item: track)
                .padding(.horizontal, 16)
            HabitRowUpcomingView(item: timer)
                .padding(.horizontal, 16)
            HabitRowUpcomingView(item: noFriends)
                .padding(.horizontal, 16)
        }
        .padding(.vertical, 16)
    }
    .preferredColorScheme(.dark)
}
