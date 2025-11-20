import SwiftUI

// MARK: - HabitRowCompletedView
// Completed habit row: single glass card (no trailing card, no progress background)
struct HabitRowCompletedView: View {
    let item: HabitInstance

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Text(item.emoji)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.name).font(.headline)
                headerLine.padding(.top, 4)
                CompletedPill().padding(.top, 12)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 16.0)
        .padding(.horizontal, 16)
        .modifier(MainCardGlass())
        // Subtle green gradient tint for completed state
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.64527, green: 0.98864, blue: 0.78765, opacity: 0.0),
                            Color(red: 0.64527, green: 0.98864, blue: 0.78765, opacity: 0.1)
                        ],
                        startPoint: .center,
                        endPoint: .bottom
                    )
                )
        )
        .contentShape(.rect(cornerRadius: 24))
    }

    // MARK: - Header
    private var headerLine: some View {
        HStack(spacing: 4) {
            Text(detailsText).foregroundStyle(.gray).font(.footnote)
            if !item.friends.isEmpty {
                Text("•").foregroundStyle(.gray).font(.footnote)
                HabitRowNowAvatarsView(friends: item.friends, size: 14, showOverflowCount: true)
            }
        }
    }

    private var detailsText: String {
        let prefix = "Every day"
        switch item.type {
        case .schedule:
            guard let s = item.startAt, let e = item.endAt else { return prefix }
            let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "H:mm"
            return "\(prefix), \(f.string(from: s)) – \(f.string(from: e))"
        case .track:
            if case .reps(_, let total) = item.progress { return "\(prefix), \(total) pages" }
            return "\(prefix)"
        case .timer:
            if case .time(let total, _) = item.progress { return "\(prefix), \(prettyHM(total))" }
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
}

// MARK: - Completed Pill
private struct CompletedPill: View {
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 12))
                .foregroundStyle(Color(red: 0.64527, green: 0.98864, blue: 0.78765))
            Text("Completed")
                .font(.footnote)
                .fontWeight(.medium)
                .foregroundStyle(Color(red: 0.64527, green: 0.98864, blue: 0.78765))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Group {
                if #available(iOS 26.0, *) {
                    Capsule().glassEffect(.clear.tint(Color(red: 0.65, green: 0.99, blue: 0.79, opacity: 0.2)),
                                          in: Capsule()).opacity(0.35)
                } else {
                    Capsule().fill(.ultraThinMaterial)
                        .overlay(Capsule().fill(Color(red: 0.65, green: 0.99, blue: 0.79, opacity: 0.2)))
                        .opacity(0.9)
                }
            }
        )
        .clipShape(Capsule())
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

    return ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 16) {
            HabitRowCompletedView(item: sched).padding(.horizontal, 16)
            HabitRowCompletedView(item: track).padding(.horizontal, 16)
            HabitRowCompletedView(item: timer).padding(.horizontal, 16)
        }
        .padding(.vertical, 16)
    }
    .preferredColorScheme(.dark)
}


