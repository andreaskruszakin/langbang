import SwiftUI

struct RequestCell: View {
    let user: UserSearchResult
    let onAccept: () -> Void
    let onDecline: () -> Void
    var onProfileTap: (() -> Void)?

    var body: some View {
        UserRow(
            userId: user.id,
            displayName: user.displayName,
            username: user.username,
            avatarURL: user.profile_image_url,
            isPremium: user.isPremium,
            accessory: AnyView(actionButtons)
        )
        .onTapGesture { onProfileTap?() }
    }
    
    private var actionButtons: some View {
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
    ZStack { AppBackground()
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
