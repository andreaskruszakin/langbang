import SwiftUI

struct FriendsListRow: View {
    let friend: UserSearchResult
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            UserRow(
                userId: friend.id,
                displayName: friend.displayName,
                username: friend.username,
                avatarURL: friend.profile_image_url,
                isPremium: friend.isPremium,
                accessory: AnyView(
                    Image(systemName: "chevron.right", variableValue: 1.0)
                        .font(.system(size: 14, weight: .semibold))
                        .imageScale(.small)
                        .symbolRenderingMode(.monochrome)
                        .foregroundStyle(.gray)
                        .frame(width: 10, height: 14)
                )
            )
        }
        .buttonStyle(.plain)
    }
}

#if DEBUG
#Preview {
    ZStack { AppBackground()
        FriendsListRow(
            friend: .init(id: UUID().uuidString, username: "adam", displayName: "Adam", profile_image_url: nil, isPremium: false),
            onTap: {}
        )
            .padding()
    }
    .preferredColorScheme(.dark)
}
#endif
