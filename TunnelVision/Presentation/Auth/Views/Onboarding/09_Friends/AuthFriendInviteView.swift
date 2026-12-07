import Foundation
import SwiftUI

struct AuthFriendInviteView: View {
    enum CopyMode {
        case onboarding
        case legacySheet
    }

    @Environment(AuthFlowManager.self) private var authManager
    private let factory: PresentationDependencyFactory
    private let copyMode: CopyMode
    @State private var shareSheetPayload: FriendInviteSharePayload?
    @State private var isPreparingShare = false
    @State private var hasHandledReviewPrompt = false

    private let isRunningPreview = ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    
    private let onPrimaryAction: (() -> Void)?
    
    init(
        factory: PresentationDependencyFactory,
        onPrimaryAction: (() -> Void)? = nil,
        copyMode: CopyMode = .onboarding
    ) {
        self.factory = factory
        self.onPrimaryAction = onPrimaryAction
        self.copyMode = copyMode
    }
    
    var body: some View {
        NavigationStack {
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
                        Text(titleText)
                            .font(.title.weight(.bold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 24)

                    VStack(spacing: 0) {
                        ForEach(benefitTexts, id: \.self) { text in
                            benefitRow(text)
                        }
                    }
                    .padding(.top, 26)
                    .padding(.horizontal, 24)

                    if let footerMessage {
                        Text(footerMessage)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 28)
                            .padding(.horizontal, 32)
                    }
                    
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
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .toolbar {
                if copyMode == .onboarding {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: {
                            authManager.continueOnboarding()
                        }) {
                            Text("Skip")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.82))
                        }
                    }
                }
            }
        }
        .sheet(item: $shareSheetPayload, onDismiss: handleShareSheetDismiss) { payload in
            ShareSheetView(items: payload.items)
        }
        .task {
            await requestReviewIfNeeded()
        }
    }

    private var titleText: String {
        switch copyMode {
        case .onboarding:
            return "You need a friend\nto unlock apps"
        case .legacySheet:
            return "Tunnelvision is more fun with friends!"
        }
    }

    private var footerMessage: String? {
        switch copyMode {
        case .onboarding:
            return "No friend = unlocks won't work"
        case .legacySheet:
            return nil
        }
    }

    private func avatar(name: String, size: CGFloat = 74) -> some View {
        ZStack {
            Circle()
                .fill(DSColors.gray15)
            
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

    private var benefitTexts: [String] {
        switch copyMode {
        case .onboarding:
            return [
                "Hit your limit and get blocked",
                "Request more time",
                "Your friend approves the unlock"
            ]
        case .legacySheet:
            return [
                "See your friends streaks and habits",
                "Partner up for your habits",
                "Build consistency together"
            ]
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

    @MainActor
    private func requestReviewIfNeeded() async {
        guard !hasHandledReviewPrompt else { return }
        hasHandledReviewPrompt = true

        guard authManager.sessionData.shouldRequestReviewAfterFoundersFeedback else { return }
        authManager.sessionData.shouldRequestReviewAfterFoundersFeedback = false

        guard !isRunningPreview else { return }

        // Request on the next screen, after the transition settles, rather than on the tap itself.
        try? await Task.sleep(for: .seconds(0.9))
        _ = AppShareHelper.rateApp()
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
                onPrimaryAction: { isPresented = false },
                copyMode: .legacySheet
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
