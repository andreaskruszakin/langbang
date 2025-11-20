import SwiftUI

/// Main content card: emoji, title, header, pill, avatars with a progress background.
struct HabitRowNowMainCard<Header: View, Avatars: View, Pill: View>: View {
    let item: HabitInstance
    let showNowHeader: Bool
    let isDragging: Bool
    let effectiveProgress: CGFloat
    @Binding var mainCardHeight: CGFloat
    @Binding var mainCardWidth: CGFloat
    let headerNow: () -> Header
    let avatars: () -> Avatars
    let remainingPill: () -> Pill

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Text(item.emoji)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.name).font(.headline)
                if showNowHeader { headerNow().padding(.top, 4) }
                remainingPill().padding(.top, 12)
            }
            Spacer(minLength: 0)
        }
        .opacity(isDragging ? 0.0 : 1.0)
        .animation(.easeInOut(duration: 0.15), value: isDragging)
        .padding(.vertical, 16.0)
        .padding(.horizontal, 16)
        .background(alignment: .leading) {
            HabitRowNowProgressBackground(progress: effectiveProgress, isDragging: isDragging)
        }
        .modifier(MainCardGlass())
        .background(
            GeometryReader { geo in
                Color.clear
                    .preference(key: MainCardSizePreferenceKey.self, value: geo.size)
            }
        )
        .contentShape(.rect(cornerRadius: 24))
    }
}

#Preview {
    let friends: [HabitFriend] = [
        .init(id: UUID(), name: "Ava", avatarURL: URL(string: "https://picsum.photos/seed/ava/64")),
        .init(id: UUID(), name: "Ben", avatarURL: URL(string: "https://picsum.photos/seed/ben/64"))
    ]
    let item = HabitInstance(id: UUID(), visionGroupId: nil, name: "Drink Water", emoji: "💧", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 3, total: 8), completed: false, friends: friends)

    return ZStack {
        Color.black.ignoresSafeArea()
        HabitRowNowMainCard(
            item: item,
            showNowHeader: true,
            isDragging: false,
            effectiveProgress: 0.4,
            mainCardHeight: .constant(100),
            mainCardWidth: .constant(320),
            headerNow: { HStack(spacing: 4) { Text("Now").foregroundStyle(.gray).font(.footnote); Text("•").foregroundStyle(.gray).font(.footnote); HabitRowNowAvatarsView(friends: friends, size: 14) } },
            avatars: { HabitRowNowAvatarsView(friends: friends, size: 18) },
            remainingPill: { HabitRowNowRemainingPill(text: "Remaining 5/8") }
        )
        .frame(width: 360)
        .padding()
    }
    .preferredColorScheme(.dark)
}


