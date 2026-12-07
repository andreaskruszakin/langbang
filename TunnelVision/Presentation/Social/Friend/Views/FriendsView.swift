import SwiftUI
import UIKit

private enum FriendsRoute: Hashable {
    case addBy(prefillReferralCode: String?)
}

struct FriendsView: View {
    private let factory: PresentationDependencyFactory
    private let initialReferralCode: String?
    @State private var vm: FriendsViewModel
    @State private var navPath = NavigationPath()
    @State private var didApplyInitialRoute = false
    @State private var showContactsPermissionPrimer = false
    @Environment(ProfileRoutingManager.self) private var profileRouter
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    init(factory: PresentationDependencyFactory, initialReferralCode: String? = nil) {
        self.factory = factory
        self.initialReferralCode = initialReferralCode
        _vm = State(initialValue: factory.profile.makeFriendsViewModel())
    }

    var body: some View {
        NavigationStack(path: $navPath) {
            ZStack {
                DSColors.surfaceElevated.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if vm.shouldShowSyncContactsCard {
                            syncContactsCard
                        }
                        addByButton
                        if !vm.pendingBuddyInvites.isEmpty { buddyUpRequestsSection }
                        if !vm.pendingRequests.isEmpty { requestsSection }
                        friendsSection
                        if !vm.contacts.isEmpty { invitesSection }
                    }
                    .padding(.vertical, 16)
                    .padding(.horizontal, 16)
                }
            }
            .onAppear { vm.onAppear() }
            .onAppear { applyInitialRouteIfNeeded() }
            .onChange(of: scenePhase) { _, newPhase in
                guard newPhase == .active else { return }
                vm.onAppDidBecomeActive()
            }
            .alert(
                "Friends",
                isPresented: Binding(
                    get: { vm.alertMessage != nil },
                    set: { if !$0 { vm.alertMessage = nil } }
                ),
                presenting: vm.alertMessage
            ) { _ in
                Button("OK", role: .cancel) {}
            } message: { message in
                Text(message)
            }
            .navigationDestination(for: FriendsRoute.self) { route in
                switch route {
                case .addBy(let prefillReferralCode):
                    AddByVisionnameView(factory: factory, prefilledText: prefillReferralCode)
                }
            }
            .navigationTitle("Your Friends")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.visible, for: .navigationBar)
            .alert("\"TunnelVision\" Would Like to Access Your Contacts", isPresented: $showContactsPermissionPrimer) {
                Button("Don't Allow", role: .cancel) { }
                Button("Continue") {
                    vm.syncContacts()
                }
            } message: {
                Text("We use your contacts to help you invite friends to TunnelVision.")
            }
        }
    }

    private var addByButton: some View {
        Button {
            navPath.append(FriendsRoute.addBy(prefillReferralCode: nil))
        } label: {
            HStack(alignment: .center, spacing: 0) {
                HStack(alignment: .center, spacing: 8) {
                    Image(systemName: "magnifyingglass", variableValue: 1.0)
                        .font(.system(size: 22, weight: .regular))
                        .imageScale(.small)
                        .symbolRenderingMode(.monochrome)
                        .foregroundStyle(.primary)
                        .frame(width: 22, height: 22)

                    Text("Enter Visionname or Referral code")
                        .font(.callout)
                        .foregroundStyle(.primary)
                }

                Spacer()

                Image(systemName: "chevron.right", variableValue: 1.0)
                    .font(.system(size: 14, weight: .semibold))
                    .imageScale(.small)
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(.gray)
                    .frame(width: 10, height: 14)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color.white.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.bottom, 8)
    }

    private var syncContactsCard: some View {
        Button(action: handleSyncContactsTap) {
            HStack(spacing: 0) {
                Image(systemName: "person.crop.circle.badge.plus")
                    .font(.system(size: 24, weight: .regular))
                    .foregroundStyle(.black)
                    .frame(width: 24, height: 24)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Sync Contacts")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.black)
                        .minimumScaleFactor(0.9)

                    Text(syncContactsSubtitle)
                        .font(.footnote)
                        .foregroundStyle(Color(white: 0.45))
                }
                .padding(.leading, 10)

                Spacer(minLength: 10)

                if vm.isLoadingContacts {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.black)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.gray)
                        .frame(width: 10, height: 14)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color.white,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var syncContactsSubtitle: String {
        if vm.isLoadingContacts {
            return "Syncing contacts..."
        }
        if vm.contactsPermissionDenied {
            return "Enable in Settings to sync"
        }
        if !vm.contacts.isEmpty {
            return "Find people you know"
        }
        return "Find people you know"
    }

    private func handleSyncContactsTap() {
        switch vm.syncContactsTapAction() {
        case .showPermissionPrimer:
            showContactsPermissionPrimer = true
        case .openSettings:
            if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                openURL(settingsURL)
            }
        case .sync:
            vm.syncContacts()
        }
    }

    private func applyInitialRouteIfNeeded() {
        guard !didApplyInitialRoute else { return }
        didApplyInitialRoute = true

        guard let initialReferralCode else { return }
        let cleaned = initialReferralCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        navPath.append(FriendsRoute.addBy(prefillReferralCode: cleaned))
    }

    private var requestsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Requests")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 4)
            ForEach(vm.pendingRequests, id: \.0.id) { pair in
                RequestCell(
                    user: pair.1,
                    onAccept: { vm.accept(request: pair.0) },
                    onDecline: { vm.decline(request: pair.0) },
                    onProfileTap: {
                        profileRouter.presentProfile(
                            userIdString: pair.1.id,
                            prefill: PublicProfilePrefill(
                                username: pair.1.username,
                                displayName: pair.1.displayName,
                                avatarURL: pair.1.profileImageUrl
                            )
                        )
                    }
                )
            }
        }
        .padding(.top, 4)
    }

    private var buddyUpRequestsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Buddy up requests")
                    .font(.headline)
                    .foregroundStyle(.white)

                if !vm.pendingBuddyInvites.isEmpty {
                    Circle()
                        .fill(.red)
                        .frame(width: 8, height: 8)
                }
            }
            .padding(.horizontal, 4)

            ForEach(vm.pendingBuddyInvites, id: \.id) { invite in
                BuddyUpRequestCell(
                    invite: invite,
                    onAccept: { vm.acceptBuddyInvite(inviteId: invite.id) },
                    onDecline: { vm.declineBuddyInvite(inviteId: invite.id) },
                    onProfileTap: {
                        profileRouter.presentProfile(
                            userIdString: invite.inviterUserId.uuidString.lowercased(),
                            prefill: PublicProfilePrefill(
                                username: invite.inviterUsername,
                                displayName: invite.inviterDisplayName,
                                avatarURL: invite.inviterAvatarURL?.absoluteString
                            )
                        )
                    }
                )
            }
        }
        .padding(.top, 4)
    }

    private var friendsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Friends")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                if !vm.friends.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "person.2")
                            .foregroundStyle(.gray)
                        Text("\(vm.friends.count)")
                            .foregroundStyle(.gray)
                    }
                    .font(.subheadline)
                }
            }
            ForEach(vm.friends, id: \.id) { f in
                FriendsListRow(friend: f) {
                    profileRouter.presentProfile(
                        userIdString: f.id,
                        prefill: PublicProfilePrefill(
                            username: f.username,
                            displayName: f.displayName,
                            avatarURL: f.profileImageUrl
                        )
                    )
                }
            }
        }
        .padding(.top, 8)
    }

    private var invitesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Invite friends to TunnelVision")
                .font(.footnote).fontWeight(.semibold)
                .foregroundStyle(.gray)
                .padding(.horizontal, 4)

            ForEach(vm.contacts) { c in
                InviteContactRow(contact: c)
            }
        }
        .padding(.top, 12)
    }
}


#Preview {
    let factory = MockAppContainer()
    FriendsView(factory: factory)
        .environment(ProfileRoutingManager())
        .preferredColorScheme(.dark)
        .withAppContainer(factory)
}
