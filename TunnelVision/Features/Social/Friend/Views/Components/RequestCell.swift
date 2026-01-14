import SwiftUI

struct RequestCell: View {
    let user: SupabaseManager.UserSearchResult
    let onAccept: () -> Void
    let onDecline: () -> Void
    var onProfileTap: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                AvatarView(
                    userId: user.id,
                    fallbackURL: user.profile_image_url,
                    size: .s,
                    border: .double(),
                    accessibilityLabel: user.displayName
                )
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(user.displayName)
                            .font(.body.weight(.regular))
                            .foregroundStyle(.white)
                        
                        if user.isPremium {
                            UserProBadge()
                        }
                    }
                    Text(user.username)
                        .font(.footnote)
                        .foregroundStyle(.gray)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { onProfileTap?() }
            Spacer()
            HStack(spacing: 12) {
                Button(action: onDecline) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .black))
                        .foregroundStyle(.gray)
                }
                .frame(width: 36, height: 36)
                .contentShape(Circle())
                .smallGlassCircle(tint: .white.opacity(0.3))

                Button(action: onAccept) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .black))
                        .foregroundStyle(.white)
                }
                .frame(width: 36, height: 36)
                .contentShape(Circle())
                .smallGlassCircle(tint: .blue)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.white.opacity(0.08),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // avatar removed in favor of AvatarView

}

// MARK: - Helpers
private struct SmallGlassCircleModifier: ViewModifier {
    let tint: Color
    func body(content: Content) -> some View {
        Group {
            if #available(iOS 26.0, *) {
                content
                    .tint(tint)
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.circle)
            } else {
                content
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.08)))
            }
        }
    }
}

private extension View {
    func smallGlassCircle(tint: Color) -> some View { self.modifier(SmallGlassCircleModifier(tint: tint)) }
}

#if DEBUG
#Preview {
    ZStack { Color.black.ignoresSafeArea()
        RequestCell(
            user: .init(id: UUID().uuidString, username: "lisa", displayName: "Lisa Simpson", profile_image_url: nil, isPremium: false),
            onAccept: {},
            onDecline: {},
            onProfileTap: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}
#endif
