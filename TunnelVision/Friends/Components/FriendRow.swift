import SwiftUI

struct FriendsListRow: View {
    let friend: SupabaseManager.UserSearchResult
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                avatar
                VStack(alignment: .leading, spacing: 2) {
                    Text(friend.displayName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("@\(friend.username)")
                        .font(.system(size: 13))
                        .foregroundStyle(.gray)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.gray)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var avatar: some View {
        Group {
            if let urlStr = friend.profile_image_url, let url = URL(string: SupabaseImageURL.transformed(urlStr, width: 50, quality: 75, resize: "cover", format: "webp")) {
                AsyncImage(url: url) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: { Color.gray.opacity(0.3) }
            } else {
                Color.gray.opacity(0.3).overlay(Image(systemName: "person.fill").foregroundStyle(.white))
            }
        }
        .frame(width: 40, height: 40)
        .clipShape(Circle())
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea()
        FriendsListRow(friend: .init(previewId: UUID().uuidString, username: "adam", displayName: "Adam", avatar: nil), onTap: {})
            .padding()
    }
    .preferredColorScheme(.dark)
}


