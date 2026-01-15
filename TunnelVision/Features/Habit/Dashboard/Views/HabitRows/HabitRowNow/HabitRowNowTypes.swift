import SwiftUI

// Preference for reading the measured size of the main card.
struct MainCardSizePreferenceKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        // Use the latest reported size (per row) instead of accumulating max across rows,
        // so each row measures its own main card independently.
        value = nextValue()
    }
}

/// Formats time as HH:MM:SS - use TimeFormatters.hms() instead
@available(*, deprecated, message: "Use TimeFormatters.hms() instead")
func format(time: TimeInterval) -> String {
    TimeFormatters.hms(time)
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
        AppBackground()
        VStack(spacing: 16) {
            // Two friends, no overflow count text
            HabitRowNowAvatarsView(friends: friends2, size: 18)
            // Five friends, shows 3 avatars + "+2"
            HabitRowNowAvatarsView(friends: friends5, size: 18, showOverflowCount: true)
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}
