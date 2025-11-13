import SwiftUI

struct RequestCell: View {
    let user: SupabaseManager.UserSearchResult
    let onAccept: () -> Void
    let onDecline: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            avatar
            VStack(alignment: .leading, spacing: 2) {
                Text(user.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                Text("@\(user.username)")
                    .font(.system(size: 13))
                    .foregroundStyle(.gray)
            }
            Spacer()
            HStack(spacing: 12) {
                Button(action: onDecline) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .buttonStyle(SmallGlassButtonStyle(tint: .white))

                Button(action: onAccept) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .buttonStyle(SmallGlassButtonStyle(tint: .white))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var avatar: some View {
        Group {
            if let urlStr = user.profile_image_url, let url = URL(string: SupabaseImageURL.transformed(urlStr, width: 50, quality: 75, resize: "cover", format: "webp")) {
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
        RequestCell(
            user: .init(previewId: UUID().uuidString, username: "lisa", displayName: "Lisa Simpson", avatar: nil),
            onAccept: {}, onDecline: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}


