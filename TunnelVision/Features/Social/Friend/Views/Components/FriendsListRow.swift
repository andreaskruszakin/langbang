import SwiftUI

struct FriendsListRow: View {
    let friend: SupabaseManager.UserSearchResult
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 8) {
                HStack(alignment: .center, spacing: 12) {
                    AvatarView(
                        userId: friend.id,
                        fallbackURL: friend.profile_image_url,
                        size: .s,
                        border: .double(),
                        accessibilityLabel: friend.displayName
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(friend.displayName)
                                .font(.body.weight(.regular))
                                .foregroundStyle(.primary)
                            
                            if friend.isPremium {
                                UserProBadge()
                            }
                        }
                        Text(friend.username) // show username without "@"
                            .font(.footnote)
                            .foregroundStyle(.gray)
                    }
                }
                .padding(.vertical, 1)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right", variableValue: 1.0)
                    .font(.system(size: 14, weight: .semibold))
                    .imageScale(.small)
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(.gray)
                    .frame(width: 10, height: 14)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color.white.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // avatar removed in favor of AvatarView
}

#if DEBUG
#Preview {
    ZStack { Color.black.ignoresSafeArea()
        FriendsListRow(
            friend: .init(id: UUID().uuidString, username: "adam", displayName: "Adam", profile_image_url: nil, isPremium: false),
            onTap: {}
        )
            .padding()
    }
    .preferredColorScheme(.dark)
}
#endif
