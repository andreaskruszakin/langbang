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
        .modifier(MainCardGlass())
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
            Text(detailsText)
                .foregroundStyle(.gray)
                .font(.footnote)
        }
    }

    /// Details text showing frequency and duration/time (e.g., "Daily, 4h" or "Daily, 22:00 – 6:00")
    private var detailsText: String {
        let prefix = showRecurrenceLabel ? item.frequencyLabel : ""
        switch item.type {
        case .schedule:
            guard let s = item.startAt, let e = item.endAt else { return prefix }
            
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
        Color.black.ignoresSafeArea()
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
