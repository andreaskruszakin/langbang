import SwiftUI

private enum FriendsRoute: Hashable {
    case publicProfile(UUID)
    case addBy
}

struct FriendsView: View {
    @StateObject private var vm = FriendsViewModel()
    @State private var navPath = NavigationPath()

    var body: some View {
        NavigationStack(path: $navPath) {
            ZStack {
                Color.black.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header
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
                case .publicProfile(let uid):
                    PublicProfileView(userId: uid)
                case .addBy:
                    AddByVisionnameView()
                }
            }
        }
    }

    private var header: some View {
        Text("Your Friends")
            .font(.system(size: 22, weight: .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
    }

    private var addByButton: some View {
        Button {
            navPath.append(FriendsRoute.addBy)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.gray)
                Text("Enter Visionname or Referral code")
                    .foregroundStyle(.gray)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.gray)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var requestsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Requests")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 4)
            ForEach(vm.pendingRequests, id: \.0.id) { pair in
                RequestCell(user: pair.1, onAccept: { vm.accept(request: pair.0) }, onDecline: { vm.decline(request: pair.0) })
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
                    if let uid = UUID(uuidString: f.id) { navPath.append(FriendsRoute.publicProfile(uid)) }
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
    FriendsView()
        .preferredColorScheme(.dark)
}


