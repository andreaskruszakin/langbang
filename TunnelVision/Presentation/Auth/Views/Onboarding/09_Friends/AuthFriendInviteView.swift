import Foundation
import SwiftUI

struct AuthFriendInviteView: View {
    @Environment(AuthFlowManager.self) private var authManager
    private let factory: PresentationDependencyFactory
    @State private var shareSheetPayload: FriendInviteSharePayload?
    @State private var isPreparingShare = false
    
    private let onPrimaryAction: (() -> Void)?
    
    init(
        factory: PresentationDependencyFactory,
        onPrimaryAction: (() -> Void)? = nil
    ) {
        self.factory = factory
        self.onPrimaryAction = onPrimaryAction
    }
    
    var body: some View {
        ZStack {
            FluidAuroraBackground()
            
            VStack(spacing: 0) {
                Spacer().frame(height: 24)

                // Avatars first
                HStack(spacing: -20) {
                    avatar(name: "memoji2")
                    avatar(name: "memoji0", size: 90)
                        .offset(y: -10)
                        .zIndex(1)
                    avatar(name: "memoji1")
                }
                .padding(.vertical, 32)
                
                // Header
                VStack(spacing: 8) {
                    Text("Tunnelvision is more fun with friends!")
                        .font(.title.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 24)

                VStack(spacing: 0) {
                    benefitRow("See your friends streaks and habits")
                    benefitRow("Partner up for your habits")
                    benefitRow("Build consistency together")
                }
                .padding(.top, 26)
                .padding(.horizontal, 24)
                
                Spacer()
                
                // Main CTA
                ActionButton(
                    title: "Invite your friends!",
                    icon: "person.crop.circle.badge.plus",
                    isLoading: isPreparingShare,
                    action: {
                        presentShareSheet()
                    }
                )
                .padding(.horizontal, 24)
            }
        }
        .sheet(item: $shareSheetPayload, onDismiss: handleShareSheetDismiss) { payload in
            ShareSheetView(items: payload.items)
        }
    }
    
    private func avatar(name: String, size: CGFloat = 74) -> some View {
        ZStack {
            Circle()
                .fill(Color(white: 0.15))
            
            Image(name)
                .resizable()
                .scaledToFill()
                .clipShape(Circle())
        }
        .frame(width: size, height: size)
        .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
    }

    private func benefitRow(_ text: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "checkmark")
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)

            Text(text)
                .font(.title3)
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 16)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(.white.opacity(0.1))
                .frame(height: 1)
        }
    }

    @MainActor
    private func presentShareSheet() {
        guard !isPreparingShare else { return }

        Task { @MainActor in
            isPreparingShare = true
            defer { isPreparingShare = false }

            let referralViewModel = factory.profile.makeReferralCodeViewModel()
            await referralViewModel.load()
            shareSheetPayload = FriendInviteSharePayload(
                items: buildShareItems(
                    shareURL: referralViewModel.shareURL,
                    shareMessage: referralViewModel.shareMessage
                )
            )
        }
    }

    private func buildShareItems(shareURL: URL?, shareMessage: String) -> [Any] {
        let trimmedMessage = shareMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        var items: [Any] = []

        if !trimmedMessage.isEmpty {
            items.append(trimmedMessage)
        }
        if let shareURL {
            items.append(shareURL)
        }
        if items.isEmpty {
            items.append("Join me on TunnelVision.")
        }

        return items
    }

    private func handleShareSheetDismiss() {
        if let onPrimaryAction {
            onPrimaryAction()
            return
        }

        guard authManager.currentState == .profileFriends else { return }
        authManager.continueOnboarding()
    }
}

private struct FriendInviteSharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
}

#Preview {
    let deps = MockAppContainer()
    AuthFriendInviteView(factory: deps)
        .withAppContainer(deps)
}

private struct AuthFriendInviteSheetPreviewHost: View {
    @State private var isPresented = true

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text("Leaderboard")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                Text("Friend invite appears when user has no friends.")
                    .font(.subheadline)
                    .foregroundStyle(.gray)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .appBackground()
        }
        .sheet(isPresented: $isPresented) {
            AuthFriendInviteView(
                factory: MockAppContainer(),
                onPrimaryAction: { isPresented = false }
            )
            .presentationDetents([.fraction(0.8)])
            .presentationDragIndicator(.visible)
        }
    }
}

#Preview("Friends Invite Medium Sheet") {
    let deps = MockAppContainer()
    AuthFriendInviteSheetPreviewHost()
        .withAppContainer(deps)
}
