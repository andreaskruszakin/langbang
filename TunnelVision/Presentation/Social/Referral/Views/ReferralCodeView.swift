import Foundation
import SwiftUI
import Observation
import UIKit
import StoreKit
import FluidGradient

struct ReferralCodeView: View {
    private let factory: PresentationDependencyFactory
    @State private var vm: ReferralCodeViewModel
    @Environment(\.openURL) private var openURL
    @State private var isReferralCodeRevealed = false
    @State private var showCopied = false
    @State private var animationTrigger = UUID()
    @State private var shareSheetPayload: ShareSheetPayload?

    init(factory: PresentationDependencyFactory, viewModel: ReferralCodeViewModel? = nil) {
        self.factory = factory
        if let viewModel {
            _vm = State(initialValue: viewModel)
        } else {
            _vm = State(initialValue: factory.profile.makeReferralCodeViewModel())
        }
    }

    var body: some View {
        @Bindable var vm = vm

        ZStack(alignment: .top) {
            AppBackground()
            topLightOverlay

            ScrollView {
                VStack(spacing: 24) {
                    heroCard(inviterName: vm.inviterName, displayName: vm.displayName, avatarURL: vm.avatarURL)

                    VStack(spacing: 10) {
                        Text(vm.rewardTitle)
                            .font(.callout.weight(.heavy))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)

                        Text(vm.rewardSubtitle)
                            .font(.callout.weight(.medium))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 8)

                    VStack(spacing: 16) {
                        Text("Your Referral Code")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.gray)

                        referralCodeRow(code: vm.referralCode)
                    }

                    ActionButton(
                        title: "Share Invite",
                        icon: "square.and.arrow.up",
                        style: .primary
                    ) {
                        shareInvite(shareURL: vm.shareURL, shareMessage: vm.shareMessage)
                    }

                    offerCodeSection(
                        referralCount: vm.referralCount,
                        referralGoal: vm.referralGoal,
                        offerCode: vm.offerCode
                    )

                    offerCard(referralCount: vm.referralCount, referralGoal: vm.referralGoal)
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 40)
            }
        }
        .task(id: vm.referralCode) {
            await animateReferralCodeReveal()
        }
        .task {
            if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] != "1" {
                await vm.load()
            }
        }
        .sheet(item: $shareSheetPayload) { payload in
            ShareSheetView(items: payload.items)
        }
    }

    private var topLightOverlay: some View {
        FluidGradient(
            blobs: [
                .white,
                .yellow,
                .orange,
                .pink,
                .purple,
                .blue
            ],
            highlights: [
                Color.white.opacity(0.6)
            ],
            speed: 0.6,
            blur: 0.9
        )
        .mask(
            LinearGradient(
                colors: [
                    Color.white,
                    Color.white.opacity(0.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .frame(height: 220)
        .frame(maxWidth: .infinity, alignment: .top)
        .opacity(0.3)
        .blendMode(.screen)
        .allowsHitTesting(false)
        .ignoresSafeArea(edges: .top)
    }

    // MARK: - Hero Card

    private func heroCard(inviterName: String, displayName: String, avatarURL: String?) -> some View {
        ReferralHeroCardView(inviterName: inviterName, displayName: displayName, avatarURL: avatarURL)
    }

    // MARK: - Referral Code

    private func referralCodeRow(code: String) -> some View {
        let copiedText = "COPIED"
        let codeCharacters = code.uppercased().map { String($0) }
        let copiedCharacters = copiedText.map { String($0) }

        // Display the active set of characters
        let displayCharacters = showCopied ? copiedCharacters : codeCharacters

        return HStack(spacing: 8) {
            ForEach(Array(displayCharacters.enumerated()), id: \.offset) { index, character in
                SlotMachineCharacterView(
                    finalCharacter: character,
                    index: index,
                    isRevealed: isReferralCodeRevealed,
                    animationTrigger: animationTrigger
                )
                .id("\(showCopied ? "copied" : "code")-\(index)")
                .transition(.asymmetric(
                    insertion: .move(edge: .top).combined(with: .opacity),
                    removal: .move(edge: .bottom).combined(with: .opacity)
                ))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: showCopied)
        .contentShape(Rectangle())
        .onTapGesture {
            copyToClipboard(code: code)
        }
    }

    private func copyToClipboard(code: String) {
        guard !showCopied else { return }

        // Copy to clipboard
        UIPasteboard.general.string = code

        // Trigger animation to show "COPIED"
        showCopied = true
        animationTrigger = UUID()

        // Revert back to code after 2.5 seconds
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            showCopied = false
            animationTrigger = UUID()
        }
    }

    // MARK: - Offer Code

    private func offerCodeSection(referralCount: Int, referralGoal: Int, offerCode: String?) -> some View {
        let isUnlocked = referralCount >= referralGoal
        let placeholderCount = max(6, offerCode?.count ?? 0)
        let displayCode = offerCode ?? String(repeating: "X", count: placeholderCount)

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Offer Code")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)

                Text("Reveals after \(referralGoal) friend invites.")
                    .font(.footnote)
                    .foregroundStyle(Color.white.opacity(0.6))
            }

            Button {
                if isUnlocked {
                    Task { await redeemOfferCode() }
                }
            } label: {
                HStack(spacing: 12) {
                    Text(displayCode)
                        .font(.title3.weight(.semibold).monospaced())
                        .foregroundStyle(isUnlocked ? .white : Color.white.opacity(0.5))

                    Spacer()

                    Image(systemName: isUnlocked ? "arrow.up.right.square" : "lock.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isUnlocked ? .white : Color.white.opacity(0.4))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.white.opacity(isUnlocked ? 0.08 : 0.04))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(Color.white.opacity(isUnlocked ? 0.2 : 0.08), lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)
            .disabled(!isUnlocked)

            HStack {
                Text("\(min(referralCount, referralGoal)) / \(referralGoal) invited")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.6))

                Spacer()

                Text(isUnlocked ? "Tap to redeem in App Store" : "Invite more to unlock")
                    .font(.footnote)
                    .foregroundStyle(Color.white.opacity(0.5))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Offer Card

    private func offerCard(referralCount: Int, referralGoal: Int) -> some View {
        let progress = min(Double(referralCount) / Double(max(referralGoal, 1)), 1.0)

        return HStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .frame(width: 92, height: 92)
                .overlay(
                    Image(systemName: "gift.fill")
                        .font(.system(size: 36, weight: .semibold))
                        .foregroundStyle(.white)
                )

            VStack(alignment: .leading, spacing: 8) {
                Text("5 FRIENDS")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.7))
                    .tracking(1.2)

                Text("1 Month of PRO")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)

                Text("Invite 5 friends to unlock 1 month of TunnelVision Pro.")
                    .font(.footnote)
                    .foregroundStyle(Color.white.opacity(0.6))
                    .multilineTextAlignment(.leading)

                progressBar(progress: progress)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
        )
    }

    private func progressBar(progress: Double) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.12))

                Capsule()
                    .fill(Color.white.opacity(0.45))
                    .frame(width: max(6, width * progress))
            }
        }
        .frame(height: 8)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Share

    private func shareInvite(shareURL: URL?, shareMessage: String) {
        let trimmedMessage = shareMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        var items: [Any] = []

        if !trimmedMessage.isEmpty {
            items.append(trimmedMessage)
        }
        if let shareURL {
            // Share URL as a first-class item so recipients/apps preserve universal-link behavior.
            items.append(shareURL)
        }
        if items.isEmpty {
            items.append("Join me on TunnelVision.")
        }

        shareSheetPayload = ShareSheetPayload(items: items)
    }

    // MARK: - Animation

    @MainActor
    private func redeemOfferCode() async {
        if #available(iOS 18.0, *) {
            if let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first {
                try? await AppStore.presentOfferCodeRedeemSheet(in: scene)
            }
            return
        }

        if let redeemURL = URL(string: "https://apps.apple.com/redeem") {
            openURL(redeemURL)
        }
    }

    @MainActor
    private func animateReferralCodeReveal() async {
        isReferralCodeRevealed = false
        try? await Task.sleep(for: .milliseconds(350))
        isReferralCodeRevealed = true
    }

}

private struct ShareSheetPayload: Identifiable {
    let id = UUID()
    let items: [Any]
}

// MARK: - Slot Machine Character View

private struct SlotMachineCharacterView: View {
    let finalCharacter: String
    let index: Int
    let isRevealed: Bool
    let animationTrigger: UUID

    @State private var displayedCharacter: String = ""
    @State private var offset: CGFloat = -60
    @State private var opacity: Double = 0

    private var staggerDelay: Double {
        Double(index) * 0.08
    }

    var body: some View {
        ZStack {
            // Background tile
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )

            // Character with vertical scroll effect
            Text(displayedCharacter)
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
                .offset(y: offset)
                .opacity(opacity)
        }
        .frame(width: 52, height: 60)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onChange(of: isRevealed) { _, revealed in
            if revealed {
                animateIn(to: finalCharacter)
            } else {
                resetState()
            }
        }
        .onChange(of: finalCharacter) { oldChar, newChar in
            // Animate transition when character changes (copy/revert)
            if isRevealed && oldChar != newChar {
                animateTransition(to: newChar)
            }
        }
        .onAppear {
            displayedCharacter = finalCharacter
            // If already revealed when appearing, animate in
            if isRevealed {
                offset = -60
                opacity = 0
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(staggerDelay)) {
                    offset = 0
                    opacity = 1
                }
            }
        }
    }

    private func animateIn(to character: String) {
        // Start from top, scroll down into place
        displayedCharacter = character
        offset = -60
        opacity = 0

        withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(staggerDelay)) {
            offset = 0
            opacity = 1
        }
    }

    private func animateTransition(to newCharacter: String) {
        // Animate old character out (scroll down)
        withAnimation(.easeIn(duration: 0.15).delay(staggerDelay)) {
            offset = 60
            opacity = 0
        }

        // After old scrolls out, bring new one in from top
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(staggerDelay + 0.15))
            displayedCharacter = newCharacter
            offset = -60
            opacity = 0

            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                offset = 0
                opacity = 1
            }
        }
    }

    private func resetState() {
        offset = -60
        opacity = 0
    }
}

#Preview("Offer Locked") {
    let factory = MockAppContainer()
    let viewModel = ReferralCodeViewModel(
        authStore: factory.authStore,
        referralService: factory.userFacade.social.referral
    )
    viewModel.referralCode = "TVX2A1"
    viewModel.referralCount = 2
    viewModel.referralGoal = 5
    viewModel.offerCode = nil

    return NavigationStack {
        ReferralCodeView(factory: factory, viewModel: viewModel)
            .preferredColorScheme(.dark)
            .withAppContainer(factory)
    }
}

#Preview("Offer Unlocked") {
    let factory = MockAppContainer()
    let viewModel = ReferralCodeViewModel(
        authStore: factory.authStore,
        referralService: factory.userFacade.social.referral
    )
    viewModel.referralCode = "TVX2A1"
    viewModel.referralCount = 5
    viewModel.referralGoal = 5
    viewModel.offerCode = "TV-1MOFREE"

    return NavigationStack {
        ReferralCodeView(factory: factory, viewModel: viewModel)
            .preferredColorScheme(.dark)
            .withAppContainer(factory)
    }
}
