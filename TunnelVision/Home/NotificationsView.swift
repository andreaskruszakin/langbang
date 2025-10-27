import SwiftUI

struct NotificationsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var supabaseManager: SupabaseManager
    @State private var pendingCount: Int = 0
    @State private var latestCreatedAt: Date? = nil
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                // Header with centered title
                ZStack {
                    Text("Activity")
                        .font(.title2).bold()
                        .foregroundColor(.white)
                    HStack(spacing: 12) {
                        Button(action: { dismiss() }) {
                            Image(systemName: "chevron.left")
                                .font(.title2)
                                .foregroundColor(.white)
                                .padding(.vertical, 8)
                        }
                        Spacer()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)

                // Friend requests row (always visible)
                NavigationLink {
                    FriendRequestsView()
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().fill(Color(white: 0.18)).frame(width: 56, height: 56)
                            Image(systemName: "person.2.fill").foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Friend requests")
                                .foregroundColor(.white)
                                .font(.system(.callout, weight: .bold))
                            Text(friendRequestSubtitle())
                                .foregroundColor(Color.white.opacity(0.7))
                                .font(.system(size: 16))
                                .lineLimit(2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundColor(.white.opacity(0.6))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.plain)

                // Empty state centered
                VStack(spacing: 12) {
                    Image(systemName: "bell.slash.fill")
                        .font(.system(size: 22, weight: .regular))
                        .foregroundColor(.white)
                    Text("No new activity")
                        .font(.system(.title2, weight: .bold))
                        .foregroundColor(.white)
                    Text("We’ll let you know when we get news for you.")
                        .foregroundColor(.white.opacity(0.7))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .toolbar(.hidden)
        .navigationBarBackButtonHidden(true)
        .onAppear { loadPendingCount() }
    }
    
    private func loadPendingCount() {
        supabaseManager.fetchPendingFriendRequestsWithDetails { pairs, _ in
            DispatchQueue.main.async {
                self.pendingCount = pairs?.count ?? 0
                self.latestCreatedAt = pairs?.first?.0.created_at
            }
        }
    }
    
    private func friendRequestSubtitle() -> String {
        if pendingCount == 0 { return "You don't have any pending requests" }
        let who = pendingCount == 1 ? "1 request" : "\(pendingCount) requests"
        let time = latestCreatedAt.map { relativeTimeString(from: $0) } ?? ""
        return "You have \(who). \(time)"
    }
    
    private func relativeTimeString(from date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

struct FriendRequestsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var supabaseManager: SupabaseManager
    @State private var pending: [(SupabaseManager.FriendRequest, SupabaseManager.UserSearchResult)] = []
    @State private var isLoading: Bool = false
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                // Header
                HStack(spacing: 12) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "chevron.down")
                            .font(.title2)
                            .foregroundColor(.white)
                            .padding(.vertical, 8)
                    }
                    Text("Friends")
                        .font(.title2).bold()
                        .foregroundColor(.white)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
                
                // Section title
                HStack {
                    Text("FRIEND REQUESTS (\(pending.count))")
                        .font(.footnote).bold()
                        .foregroundColor(.white.opacity(0.8))
                    Spacer()
                    Text("Sent")
                        .foregroundColor(.white.opacity(0.7))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                
                if isLoading {
                    ProgressView()
                        .tint(.white)
                        .padding(.top, 20)
                }
                
                List {
                    ForEach(Array(pending.enumerated()), id: \.element.0.id) { index, pair in
                        let request = pair.0
                        let user = pair.1
                        NavigationLink(destination: PublicProfileView(userId: UUID(uuidString: user.id) ?? UUID())) {
                            HStack(spacing: 12) {
                                let t = SupabaseImageURL.transformed(user.profile_image_url ?? "", width: 56, quality: 75, resize: "cover", format: "webp")
                                AsyncImage(url: URL(string: t)) { phase in
                                    switch phase {
                                    case .success(let image): image.resizable().scaledToFill()
                                    default: Image(systemName: "person.crop.circle.fill").resizable().scaledToFill().foregroundColor(.white)
                                    }
                                }
                                .frame(width: 56, height: 56)
                                .clipShape(Circle())
                                .background(Circle().fill(Color(white: 0.18)))
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(user.displayName ?? user.username)
                                        .foregroundColor(.white)
                                        .font(.system(size: 17, weight: .semibold))
                                    Text(user.username)
                                        .foregroundColor(.white.opacity(0.7))
                                }
                                Spacer()
                                Button(action: { accept(request: request, at: index) }) {
                                    Text("ACCEPT")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(Color(white: 0.22))
                                        .clipShape(Capsule())
                                }
                                Image(systemName: "ellipsis")
                                    .rotationEffect(.degrees(90))
                                    .foregroundColor(.white.opacity(0.7))
                            }
                        }
                        .listRowBackground(Color.black)
                    }
                    .onDelete(perform: { indexSet in
                        for index in indexSet { decline(request: pending[index].0, at: index) }
                    })
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(Color.black)
                
                Spacer()
            }
        }
        .toolbar(.hidden)
        .navigationBarBackButtonHidden(true)
        .onAppear { loadPending() }
    }
    
    private func loadPending() {
        isLoading = true
        supabaseManager.fetchPendingFriendRequestsWithDetails { pairs, _ in
            DispatchQueue.main.async {
                self.isLoading = false
                self.pending = pairs ?? []
            }
        }
    }
    
    private func accept(request: SupabaseManager.FriendRequest, at index: Int) {
        guard let id = request.id else { return }
        supabaseManager.acceptFriendRequest(requestId: id) { success, _ in
            if success {
                DispatchQueue.main.async { self.pending.remove(at: index) }
            }
        }
    }
    
    private func decline(request: SupabaseManager.FriendRequest, at index: Int) {
        guard let id = request.id else { return }
        supabaseManager.declineFriendRequest(requestId: id) { success, _ in
            if success {
                DispatchQueue.main.async { self.pending.remove(at: index) }
            }
        }
    }
}

#Preview {
    NavigationStack { NotificationsView().environmentObject(SupabaseManager.shared) }
}


