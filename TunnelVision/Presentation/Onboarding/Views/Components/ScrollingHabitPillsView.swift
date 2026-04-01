import SwiftUI

/// Auto-scrolling habit pills display for onboarding.
struct ScrollingHabitPillsView: View {
    
    private let scrollSpeed: CGFloat = 0.5
    
    private static let habitRows: [[HabitPill]] = [
        [
            HabitPill(title: "🧘 Meditate"),
            HabitPill(title: "🤥 Don't lie"),
            HabitPill(title: "🏦 Savings"),
            HabitPill(title: "💅 Do nails"),
            HabitPill(title: "📖 Read"),
        ],
        [
            HabitPill(title: "📝 Journal"),
            HabitPill(title: "🤬 Don't swear"),
            HabitPill(title: "🗄️ Archive docs"),
            HabitPill(title: "🚶‍♀️ Silent walk"),
            HabitPill(title: "🎯 Focus session"),
        ],
        [
            HabitPill(title: "🤥 Don't lie"),
            HabitPill(title: "💸 Pay bills"),
            HabitPill(title: "🧸 Pick up toys"),
            HabitPill(title: "😴 Sleep 8 hours"),
            HabitPill(title: "🎨 Creative time"),
        ],
        [
            HabitPill(title: "📱 Phone-free"),
            HabitPill(title: "🪴 Water plants"),
            HabitPill(title: "🎵 Practice music"),
            HabitPill(title: "💧 Drink water"),
            HabitPill(title: "🧹 Tidy space"),
        ],
        [
            HabitPill(title: "✨ Main character"),
            HabitPill(title: "🌿 Touch grass"),
            HabitPill(title: "📵 No doomscroll"),
            HabitPill(title: "🥗 Eat healthy"),
            HabitPill(title: "📞 Call a friend"),
        ],
        [
            HabitPill(title: "🏃 Workout"),
            HabitPill(title: "🤡 Stop overthinking"),
            HabitPill(title: "💅 Unbothered era"),
            HabitPill(title: "🧠 Learn something"),
            HabitPill(title: "🛁 Self-care"),
        ],
    ]
    
    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 4) {
                ForEach(Array(habitRows.enumerated()), id: \.offset) { index, row in
                    InfiniteScrollRow(
                        pills: row,
                        speed: scrollSpeed,
                        direction: index.isMultiple(of: 2) ? .left : .right,
                        initialOffset: CGFloat(index * 50)
                    )
                }
            }
            .rotationEffect(.degrees(-8))
            .frame(width: geometry.size.width * 1.3, height: geometry.size.height)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
            .mask(edgeFadeMask)
        }
        .clipped()
    }

    private var habitRows: [[HabitPill]] { Self.habitRows }
    
    private var edgeFadeMask: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.clear, .white], startPoint: .top, endPoint: .bottom)
                .frame(height: 120)
            Color.white
            LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 140)
        }
    }
}

// MARK: - Infinite Scroll Row

private struct InfiniteScrollRow: View {
    let pills: [HabitPill]
    let speed: CGFloat
    let direction: Direction
    let initialOffset: CGFloat
    
    enum Direction { case left, right }
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startDate = Date.now
    
    private var rowWidth: CGFloat {
        let pillWidth: CGFloat = 130
        let pillSpacing: CGFloat = 10
        let totalSpacing = CGFloat(max(pills.count - 1, 0)) * pillSpacing
        return CGFloat(pills.count) * pillWidth + totalSpacing
    }
    
    var body: some View {
        Group {
            if reduceMotion {
                scrollingRow(offset: initialOffset)
            } else {
                TimelineView(.periodic(from: .now, by: 1.0 / 24.0)) { timeline in
                    let elapsed = timeline.date.timeIntervalSince(startDate)
                    let pointsPerSecond: CGFloat = speed * 30
                    let travel = CGFloat(elapsed) * pointsPerSecond
                    let cycle = max(rowWidth, 1)
                    let shift = travel.truncatingRemainder(dividingBy: cycle)
                    let directionMultiplier: CGFloat = direction == .left ? -1 : 1
                    let offset = directionMultiplier * shift + initialOffset
                    scrollingRow(offset: offset)
                }
            }
        }
        .frame(height: 44)
        .clipped()
        .onAppear {
            startDate = Date.now
        }
    }

    private func scrollingRow(offset: CGFloat) -> some View {
        HStack(spacing: 10) {
            ForEach(0..<3, id: \.self) { _ in
                ForEach(pills) { pill in
                    HabitPillView(pill: pill)
                }
            }
        }
        .offset(x: offset)
    }
}

// MARK: - Model

struct HabitPill: Identifiable {
    let id: String
    let title: String

    init(title: String) {
        self.id = title
        self.title = title
    }
}

// MARK: - Pill View

private struct HabitPillView: View {
    let pill: HabitPill
    
    var body: some View {
        Text(pill.title)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(.white)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.12))
            .clipShape(Capsule())
    }
}

#Preview {
    ZStack {
        AppBackground()
        ScrollingHabitPillsView()
            .frame(height: 400)
    }
}
