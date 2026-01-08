import SwiftUI

struct LikeRow: View {
    let users: [SupabaseManager.UserSearchResult]
    let count: Int
    var onProfileTap: ((UUID) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text("Likes")
                    .font(.system(.title2, weight: .semibold))
                Text("\(count)")
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(users, id: \.id) { user in
                        VStack(spacing: 4) {
                            ZStack(alignment: .bottomTrailing) {
                                AvatarView(
                                    userId: user.id,
                                    fallbackURL: user.profile_image_url,
                                    size: .xl,
                                    border: .none,
                                    accessibilityLabel: user.displayName
                                )
                                Text("❤️")
                                    .font(.title2)
                                    .offset(x: 2, y: 2)
                            }
                            Text(user.username)
                                .font(.system(.caption, weight: .medium))
                                .lineLimit(1)
                        }
                        .frame(width: 71)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if let uuid = UUID(uuidString: user.id) {
                                onProfileTap?(uuid)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // avatar helper removed in favor of AvatarView
}

#if DEBUG
private let previewLikes: [SupabaseManager.UserSearchResult] = [
    .init(previewId: UUID().uuidString, username: "ava", displayName: "Ava", avatar: "https://picsum.photos/seed/ava/200"),
    .init(previewId: UUID().uuidString, username: "ben", displayName: "Ben", avatar: "https://picsum.photos/seed/ben/200"),
    .init(previewId: UUID().uuidString, username: "cara", displayName: "Cara", avatar: "https://picsum.photos/seed/cara/200"),
    .init(previewId: UUID().uuidString, username: "dan", displayName: "Dan", avatar: "https://picsum.photos/seed/dan/200"),
    .init(previewId: UUID().uuidString, username: "eli", displayName: "Eli", avatar: "https://picsum.photos/seed/eli/200")
]

#Preview("Likes Row – sample users") {
    ZStack { Color.black.ignoresSafeArea()
        LikeRow(
            users: previewLikes,
            count: previewLikes.count
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}

// Convenience init for previews since the model has a custom Decodable init
extension SupabaseManager.UserSearchResult {
    init(previewId: String, username: String, displayName: String, avatar: String? = nil, isPremium: Bool = false) {
        self.id = previewId
        self.username = username
        self.displayName = displayName
        self.profile_image_url = avatar
        self.isPremium = isPremium
        self.friendRequestStatus = SupabaseManager.UserSearchResult.FriendRequestStatus.none
    }
}
#endif


