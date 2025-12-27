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
        .modifier(MainCardGlass())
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
            Text(detailsText)
                .foregroundStyle(.gray)
                .font(.footnote)
        }
    }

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

#Preview("Skipped Variants") {
    let sched = HabitInstance(id: UUID(), visionGroupId: nil, name: "Gym", emoji: "🏋️‍♂️", type: .schedule, startAt: Date(), endAt: Date().addingTimeInterval(7200), progress: .reps(done: 0, total: 1), completed: false, skipped: true, friends: [])
    let track = HabitInstance(id: UUID(), visionGroupId: nil, name: "Read", emoji: "📚", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 0, total: 30), completed: false, skipped: true, friends: [])

    return ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 16) {
            HabitRowSkippedView(item: sched).padding(.horizontal, 16)
            HabitRowSkippedView(item: track).padding(.horizontal, 16)
        }
        .padding(.vertical, 16)
    }
    .preferredColorScheme(.dark)
}
