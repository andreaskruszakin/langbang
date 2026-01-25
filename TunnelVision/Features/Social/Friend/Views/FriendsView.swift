import SwiftUI

private enum FriendsRoute: Hashable {
    case addBy
}

struct FriendsView: View {
    private let dependencies: AppDependencies
    @StateObject private var vm: FriendsViewModel
    @State private var navPath = NavigationPath()
    @EnvironmentObject private var profileRouter: ProfileRoutingManager

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        _vm = StateObject(wrappedValue: FriendsViewModel(dependencies: dependencies))
    }

    var body: some View {
        NavigationStack(path: $navPath) {
            ZStack {
                Color(red: 0.1098, green: 0.1098, blue: 0.1192).ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        // Removed custom header; using native navigation title instead
                        addByButton
                        if !vm.pendingRequests.isEmpty { requestsSection }
                        friendsSection
                        invitesSection
                    }
                    .padding(.vertical, 16)
                    .padding(.horizontal, 16)
                }
            }
            .onAppear { vm.onAppear() }
            .alert(item: Binding(
                get: { vm.alertMessage.map { AlertItem(message: $0) } },
                set: { _ in vm.alertMessage = nil }
            )) { item in
                Alert(title: Text("Friends"), message: Text(item.message), dismissButton: .default(Text("OK")))
            }
            .navigationDestination(for: FriendsRoute.self) { route in
                switch route {
                case .addBy:
                    AddByVisionnameView(dependencies: dependencies)
                }
            }
            .navigationTitle("Your Friends")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
        }
    }

    private var addByButton: some View {
        Button {
            navPath.append(FriendsRoute.addBy)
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
        .padding(.top, 32)     // 16 (VStack spacing) + 32 = 48 above
        .padding(.bottom, 28)  // 16 (VStack spacing) + 28 + 4 (requestsSection top) = 48 below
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
                                avatarURL: pair.1.profile_image_url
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
                            avatarURL: f.profile_image_url
                        )
                    )
                }
            }
        }
        .padding(.top, 8)
    }

    private var invitesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("INVITE FRIENDS TO TUNNELVISION")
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

private struct AlertItem: Identifiable { let id = UUID(); let message: String }

#Preview {
    let deps = AppDependencies()
    return FriendsView(dependencies: deps)
        .environmentObject(ProfileRoutingManager())
        .preferredColorScheme(.dark)
        .withAppDependencies(deps)
}
