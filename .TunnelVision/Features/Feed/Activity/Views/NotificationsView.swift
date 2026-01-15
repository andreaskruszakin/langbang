import SwiftUI

struct NotificationsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var supabase: SupabaseManager
    @StateObject private var vm: ActivityViewModel
    @State private var showFriendsSheet: Bool = false

    init() {
        let supabase = SupabaseManager.shared
        _vm = StateObject(wrappedValue: ActivityViewModel(
            supabase: supabase,
            socialRepository: supabase.repositoryRegistry.socialRepository
        ))
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    FriendRequestsCard(
                        pendingCount: vm.pendingRequestCount,
                        firstRequester: vm.firstRequesterName,
                        latestDate: vm.latestRequestCreatedAt,
                        onTap: { showFriendsSheet = true }
                    )

                    if vm.notificationsNew.isEmpty && vm.notificationsWeek.isEmpty {
                        NoActivityView()
                            .frame(minHeight: 320)
                    } else {
                        if !vm.notificationsNew.isEmpty {
                            sectionHeader("NEW")
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(vm.notificationsNew) { item in row(for: item) }
                            }
                        }

                        if !vm.notificationsWeek.isEmpty {
                            sectionHeader("LAST 7 DAYS")
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(vm.notificationsWeek) { item in row(for: item) }
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle("Activity")
        .navigationBarTitleDisplayMode(.inline)
        // Remove custom back button to avoid duplicate chevrons
        .onAppear { vm.onAppear() }
        .sheet(isPresented: $showFriendsSheet) {
            NavigationStack { FriendsView() }
                .presentationDetents([.medium, .large])
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.gray)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func row(for item: ActivityViewModel.ActivityItem) -> some View {
        if let pid = item.postId {
            NavigationLink {
                PostCommentsView(source: .postId(pid))
            } label: {
                ActivityRow(item: item)
            }
            .buttonStyle(.plain)
        } else {
            ActivityRow(item: item)
        }
    }
}

#Preview {
    NavigationStack {
        NotificationsView()
            .environmentObject(SupabaseManager.shared)
            .environmentObject(ProfileRoutingManager())
    }
    .preferredColorScheme(.dark)
}
