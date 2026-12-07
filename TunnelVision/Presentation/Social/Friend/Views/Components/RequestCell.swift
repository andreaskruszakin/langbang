import SwiftUI

struct RequestCell: View {
    let user: UserSearchResult
    let onAccept: () -> Void
    let onDecline: () -> Void
    var onProfileTap: (() -> Void)?
    
    @State private var profileTapFeedbackTrigger = false
    @State private var acceptTapFeedbackTrigger = false
    @State private var declineTapFeedbackTrigger = false

    var body: some View {
        UserRow(
            userId: user.id,
            displayName: user.displayName,
            username: user.username,
            avatarURL: user.profileImageUrl,
            isPremium: user.isPremium,
            accessory: AnyView(actionButtons)
        )
        .onTapGesture {
            profileTapFeedbackTrigger.toggle()
            onProfileTap?()
        }
        .sensoryFeedback(.impact(weight: .light), trigger: profileTapFeedbackTrigger)
    }
    
    private var actionButtons: some View {
        HStack(spacing: 12) {
            Button {
                declineTapFeedbackTrigger.toggle()
                onDecline()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .black))
                    .foregroundStyle(.gray)
            }
            .accessibilityLabel("Decline request")
            .frame(width: 36, height: 36)
            .contentShape(Circle())
            .smallGlassCircle(tint: .white.opacity(0.3))
            .sensoryFeedback(.impact(weight: .light), trigger: declineTapFeedbackTrigger)

            Button {
                acceptTapFeedbackTrigger.toggle()
                onAccept()
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .black))
                    .foregroundStyle(.white)
            }
            .accessibilityLabel("Accept request")
            .frame(width: 36, height: 36)
            .contentShape(Circle())
            .smallGlassCircle(tint: .blue)
            .sensoryFeedback(.success, trigger: acceptTapFeedbackTrigger)
        }
    }

    // avatar removed in favor of AvatarView

}

#if DEBUG
#Preview {
    ZStack { AppBackground()
        RequestCell(
            user: .init(id: UUID().uuidString, username: "lisa", displayName: "Lisa Simpson", profileImageUrl: nil, isPremium: false),
            onAccept: {},
            onDecline: {},
            onProfileTap: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}
#endif
