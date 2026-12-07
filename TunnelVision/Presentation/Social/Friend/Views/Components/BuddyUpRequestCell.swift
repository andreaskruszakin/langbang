import SwiftUI

struct BuddyUpRequestCell: View {
    let invite: HabitBuddyInvite
    let onAccept: () -> Void
    let onDecline: () -> Void
    var onProfileTap: (() -> Void)?

    @State private var profileTapFeedbackTrigger = false
    @State private var acceptTapFeedbackTrigger = false
    @State private var declineTapFeedbackTrigger = false

    var body: some View {
        UserRow(
            userId: invite.inviterUserId.uuidString.lowercased(),
            displayName: invite.inviterResolvedName,
            username: "Buddy up on \(invite.habitTitle)",
            avatarURL: invite.inviterAvatarURL?.absoluteString,
            isPremium: invite.inviterIsPremium,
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
            .accessibilityLabel("Decline invite")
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
            .accessibilityLabel("Accept invite")
            .frame(width: 36, height: 36)
            .contentShape(Circle())
            .smallGlassCircle(tint: .blue)
            .sensoryFeedback(.success, trigger: acceptTapFeedbackTrigger)
        }
    }
}

#if DEBUG
#Preview {
    ZStack { AppBackground()
        BuddyUpRequestCell(
            invite: HabitBuddyInvite(
                id: UUID(),
                habitId: UUID(),
                habitTitle: "Read before bed",
                inviterUserId: UUID(),
                inviterUsername: "olim",
                inviterDisplayName: "Olim",
                inviterAvatarURL: nil,
                inviterIsPremium: false,
                status: .pending,
                createdAt: Date.now
            ),
            onAccept: {},
            onDecline: {},
            onProfileTap: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}
#endif
