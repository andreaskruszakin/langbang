import SwiftUI

// MARK: - HabitRowUpcomingView
// Upcoming habit row: single main card + trailing play card; no progress bar
struct HabitRowUpcomingView: View {
    let item: HabitInstance
    var onStart: ((UUID) -> Void)? = nil
    var onOpenDetail: (() -> Void)? = nil
    var isPastDay: Bool = false
    var isFutureDay: Bool = false  // Hide play button for future days

    @State private var mainCardHeight: CGFloat = 0
    @State private var mainCardWidth: CGFloat = 0

    /// Whether to show the trailing play/start button
    private var showPlayButton: Bool {
        !isFutureDay  // Show for today and past days, hide for future
    }

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                GlassEffectContainer(spacing: 4) {
                    HStack(spacing: 8) {
                        mainCard
                            .onTapGesture { onOpenDetail?() }
                        if showPlayButton {
                            trailingPlayCard
                        }
                    }
                }
                .glassEffectTransition(.matchedGeometry)
            } else {
                HStack(spacing: 8) {
                    mainCard
                        .onTapGesture { onOpenDetail?() }
                    if showPlayButton {
                        trailingPlayCard
                    }
                }
            }
        }
        .onPreferenceChange(MainCardSizePreferenceKey.self) { size in
            if size.height > 0 { mainCardHeight = size.height }
            if size.width > 0 { mainCardWidth = size.width }
        }
    }

    private var mainCard: some View {
        HStack(alignment: .top, spacing: 16) {
            Text(item.emoji)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.name).font(.headline)
                headerLine.padding(.top, 4)
                upcomingPill.padding(.top, 12)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 16.0)
        .padding(.horizontal, 16)
        .modifier(MainCardGlass())
        .background(
            GeometryReader { geo in
                Color.clear
                    .preference(key: MainCardSizePreferenceKey.self, value: geo.size)
            }
        )
        .contentShape(.rect(cornerRadius: 24))
    }

    private var trailingPlayCard: some View {
        Button(action: { onStart?(item.id) }) {
            ZStack {
                Image(systemName: isPastDay ? "checkmark" : "play.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            .frame(width: 60, height: max(52, mainCardHeight))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .modifier(TrailingCardGlass())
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
            if let s = item.startAt, let e = item.endAt {
                let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "H:mm"
                return "\(prefix), \(f.string(from: s)) – \(f.string(from: e))"
            }
            return prefix
        case .track:
            if case .reps(_, let total) = item.progress { return "\(prefix), \(total) pages" }
            return prefix
        case .timer:
            if case .time(let total, _) = item.progress { return "\(prefix), \(prettyHM(total))" }
            return prefix
        }
    }

    private var upcomingPill: some View {
        HStack(spacing: 6) {
            Image(systemName: "clock")
                .font(.system(size: 12))
                .foregroundStyle(Color.gray)
            Text(pillText)
                .font(.footnote)
                .fontWeight(.medium)
                .foregroundStyle(Color.gray)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Group {
                if #available(iOS 26.0, *) {
                    Capsule().glassEffect(.clear.tint(Color.white.opacity(0.08)), in: Capsule()).opacity(0.35)
                } else {
                    Capsule().fill(.ultraThinMaterial)
                        .overlay(Capsule().fill(Color.white.opacity(0.08)))
                        .opacity(0.9)
                }
            }
        )
        .clipShape(Capsule())
    }

    private var pillText: String {
        if let s = item.startAt { return startingInText(from: s) }
        return "Not started"
    }

    private func startingInText(from start: Date) -> String {
        let diff = max(0, Int(start.timeIntervalSince(Date())))
        if diff == 0 { return "Not started" }
        let h = diff / 3600
        let m = (diff % 3600) / 60
        if h > 0 { return "Starting in \(h)h \(m)m" }
        return "Starting in \(m)m"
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

#Preview("Upcoming Variants") {
    let friends5: [HabitFriend] = [
        .init(id: UUID(), name: "Ava", avatarURL: URL(string: "https://picsum.photos/seed/ava/64")),
        .init(id: UUID(), name: "Ben", avatarURL: URL(string: "https://picsum.photos/seed/ben/64")),
        .init(id: UUID(), name: "Cara", avatarURL: URL(string: "https://picsum.photos/seed/cara/64")),
        .init(id: UUID(), name: "Dan", avatarURL: URL(string: "https://picsum.photos/seed/dan/64")),
        .init(id: UUID(), name: "Eli", avatarURL: URL(string: "https://picsum.photos/seed/eli/64"))
    ]
    let now = Date();
        let sched = HabitInstance(id: UUID(), visionGroupId: nil, name: "Meditation", emoji: "🧘", type: .schedule, startAt: now.addingTimeInterval(60*60*7), endAt: now.addingTimeInterval(60*60*8+30*60), progress: .reps(done: 0, total: 1), completed: false, friends: friends5)
        let track = HabitInstance(id: UUID(), visionGroupId: nil, name: "Reading Pages", emoji: "📕", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 0, total: 30), completed: false, friends: friends5)
        let sleep = HabitInstance(id: UUID(), visionGroupId: nil, name: "Sleep", emoji: "😴", type: .schedule, startAt: now.addingTimeInterval(60*60*7), endAt: now.addingTimeInterval(60*60*15), progress: .reps(done: 0, total: 1), completed: false, friends: Array(friends5.prefix(2)))

    return ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 16) {
            HabitRowUpcomingView(item: sched)
                .padding(.horizontal, 16)
            HabitRowUpcomingView(item: track)
                .padding(.horizontal, 16)
            HabitRowUpcomingView(item: sleep)
                .padding(.horizontal, 16)
        }
        .padding(.vertical, 16)
    }
    .preferredColorScheme(.dark)
}


