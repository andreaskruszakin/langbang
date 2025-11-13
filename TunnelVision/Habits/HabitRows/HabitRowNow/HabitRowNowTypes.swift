import SwiftUI

// Preference for reading the measured size of the main card.
struct MainCardSizePreferenceKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        value = CGSize(width: max(value.width, next.width), height: max(value.height, next.height))
    }
}

func format(time: TimeInterval) -> String {
    let t = Int(time)
    let h = t / 3600, m = (t % 3600) / 60, s = t % 60
    return String(format: "%02d:%02d:%02d", h, m, s)
}

// Small subviews
struct HabitRowNowAvatarsView: View {
    let friends: [HabitFriend]
    let size: CGFloat
    var showOverflowCount: Bool = false
    var body: some View {
        HStack(spacing: 4) {
            HStack(spacing: -6) {
                ForEach(friends.prefix(3)) { f in
                    if let url = f.avatarURL?.absoluteString {
                        CachedAsyncImage(url: url, transform: TransformOptions(width: Int(size*1.4), quality: 65)) { img in
                            img.resizable().scaledToFill()
                        } placeholder: { Circle().fill(Color.gray.opacity(0.3)) }
                        .frame(width: size, height: size)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(.gray, lineWidth: 1))
                    } else {
                        Circle().fill(Color.gray.opacity(0.3))
                            .frame(width: size, height: size)
                            .overlay(Circle().stroke(.gray, lineWidth: 1))
                    }
                }
            }
            if showOverflowCount {
                let remaining = max(0, friends.count - 3)
                if remaining > 0 {
                    Text("+\(remaining)")
                        .foregroundStyle(.gray)
                        .font(.footnote)
                        .fontWeight(.medium)
                }
            }
        }
    }
}

struct HabitRowNowRemainingPill: View {
    let text: String
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "circle.fill")
                .foregroundStyle(Color(red: 0.0, green: 0.82571, blue: 0.66777))
                .font(.system(size: 10))
                .shadow(color: Color(red: 0.0, green: 0.82571, blue: 0.66777, opacity: 0.7), radius: 4)
            Text(text)
                .foregroundStyle(Color(red: 0.0, green: 0.82571, blue: 0.66777))
                .font(.footnote)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            Group {
                if #available(iOS 26.0, *) {
                    Capsule().glassEffect(.clear.tint(Color(red: 0.0, green: 0.13, blue: 0.11, opacity: 0.4)),
                                          in: Capsule()).opacity(0.3)
                } else {
                    Capsule().fill(.ultraThinMaterial)
                        .overlay(Capsule().fill(Color(red: 0.0, green: 0.13, blue: 0.11, opacity: 0.4)))
                }
            }
        )
        .clipShape(Capsule())
    }
}

#Preview("Elements") {
    let friends2: [HabitFriend] = [
        .init(id: UUID(), name: "Ava", avatarURL: URL(string: "https://picsum.photos/seed/ava/64")),
        .init(id: UUID(), name: "Ben", avatarURL: URL(string: "https://picsum.photos/seed/ben/64"))
    ]
    let friends5: [HabitFriend] = [
        .init(id: UUID(), name: "Ava", avatarURL: URL(string: "https://picsum.photos/seed/ava/64")),
        .init(id: UUID(), name: "Ben", avatarURL: URL(string: "https://picsum.photos/seed/ben/64")),
        .init(id: UUID(), name: "Cara", avatarURL: URL(string: "https://picsum.photos/seed/cara/64")),
        .init(id: UUID(), name: "Dan", avatarURL: URL(string: "https://picsum.photos/seed/dan/64")),
        .init(id: UUID(), name: "Eli", avatarURL: URL(string: "https://picsum.photos/seed/eli/64"))
    ]
    return ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 16) {
            // Two friends, no overflow count text
            HabitRowNowAvatarsView(friends: friends2, size: 18)
            // Five friends, shows 3 avatars + "+2"
            HabitRowNowAvatarsView(friends: friends5, size: 18, showOverflowCount: true)
            HabitRowNowRemainingPill(text: "Remaining 5/8")
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}
