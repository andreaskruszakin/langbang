import SwiftUI

private enum FriendsRoute: Hashable {
    case publicProfile(UUID)
}

struct FriendsView: View {
    @Environment(\.presentationMode) var presentationMode
    @StateObject private var supabaseManager = SupabaseManager.shared
    @StateObject private var discoveryManager = DiscoveryManager.shared
    
    // Search functionality
    @State private var searchText = ""
    @State private var searchResults: [SupabaseManager.UserSearchResult] = []
    @State private var isSearching = false
    
    // Friend system state
    @State private var pendingRequests: [(SupabaseManager.FriendRequest, SupabaseManager.UserSearchResult)] = []
    @State private var friends: [SupabaseManager.UserSearchResult] = []
    @State private var sentRequests: Set<String> = []
    
    // Friend suggestions state
    @State private var friendSuggestions: [DiscoveryManager.EnhancedUserSearchResult] = []
    @State private var isLoadingSuggestions = false
    
    // UI state
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var isLoadingRequests = false
    @State private var isLoadingFriends = false
    @State private var selectedTab = 0 // 0: Search, 1: Requests, 2: Friends
    // Navigation
    @State private var navPath = NavigationPath()
    private struct IdentUUID: Identifiable { let id: UUID }
    @State private var sheetUser: IdentUUID? = nil
    
    var body: some View {
        NavigationStack(path: $navPath) {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                HStack {
                    Button(action: {
                        presentationMode.wrappedValue.dismiss()
                    }) {
                        Image(systemName: "chevron.down")
                            .font(.title2)
                            .foregroundColor(.white)
                            .padding()
                    }
                    
                    Spacer()
                    
                    Text("Friends")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    
                    Spacer()
                }
                
                // Tab Selector
                HStack(spacing: 0) {
                    FriendsTabButton(title: "Search", isSelected: selectedTab == 0, requestCount: nil, action: { selectedTab = 0 })
                    
                    FriendsTabButton(title: "Requests", isSelected: selectedTab == 1, requestCount: pendingRequests.count, action: { selectedTab = 1 })
                    
                    FriendsTabButton(title: "Friends", isSelected: selectedTab == 2, requestCount: friends.count, action: { selectedTab = 2 })
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                
                // Content based on selected tab
                ScrollView {
                    VStack(spacing: 16) {
                        switch selectedTab {
                        case 0:
                            SearchTabContent()
                        case 1:
                            RequestsTabContent()
                        case 2:
                            FriendsTabContent()
                        default:
                            SearchTabContent()
                        }
                        
                        Spacer(minLength: 100)
                    }
                    .padding(.top, 16)
                }
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            loadPendingRequests()
            loadFriends()
            loadFriendSuggestions()
        }
        .alert("Friends", isPresented: $showingAlert) {
            Button("OK") { }
        } message: {
            Text(alertMessage)
        }
        .navigationDestination(for: FriendsRoute.self) { route in
            switch route {
            case .publicProfile(let uid):
                PublicProfileView(userId: uid)
                    .environmentObject(supabaseManager)
            }
        }
        .sheet(item: $sheetUser) { uid in
            PublicProfileView(userId: uid.id)
                .environmentObject(supabaseManager)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        }
    }
    
    // MARK: - Tab Contents
    
    @ViewBuilder
    private func SearchTabContent() -> some View {
        VStack(spacing: 16) {
            // Search Bar
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.gray)
                    .font(.system(size: 16))
                
                TextField("Add or search friends", text: $searchText)
                    .foregroundColor(.white)
                    .font(.system(size: 16))
                    .onSubmit {
                        searchUsers()
                    }
                    .onChange(of: searchText) { _, newValue in
                        if newValue.isEmpty {
                            searchResults = []
                        } else if newValue.count >= 2 {
                            // Debounce search
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                if searchText == newValue {
                                    searchUsers()
                                }
                            }
                        }
                    }
                
                if isSearching {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .scaleEffect(0.8)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(.systemGray6).opacity(0.3))
            .cornerRadius(10)
            .padding(.horizontal, 16)
            
            // Search Results
            if !searchResults.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    Text("SEARCH RESULTS")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 24)
                    
                    ForEach(searchResults) { user in
                        UserSearchResultRow(
                            user: user,
                            isRequestSent: sentRequests.contains(user.id),
                            onSendRequest: {
                                sendFriendRequest(to: user)
                            }
                        )
                        .contentShape(Rectangle())
                        .onTapGesture { presentUserSheet(user.id) }
                    }
                }
            } else if searchText.isEmpty {
                // Share Invite Link Card when not searching
                VStack(spacing: 20) {
                    Text("Start typing to search for users")
                        .font(.body)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                        .padding(.top, 40)
                    
                    // Share Invite Link Card
                    ShareInviteCardView()
                    
                    // People You May Know Section
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text("People You May Know")
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                            
                            Spacer()
                            
                            if isLoadingSuggestions {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    .scaleEffect(0.8)
                            } else {
                                Button("Refresh") {
                                    loadFriendSuggestions()
                                }
                                .font(.caption)
                                .foregroundColor(.blue)
                            }
                        }
                        .padding(.horizontal, 16)
                        
                        if isLoadingSuggestions {
                            HStack {
                                Spacer()
                                Text("Finding people you may know...")
                                    .font(.body)
                                    .foregroundColor(.gray)
                                Spacer()
                            }
                            .padding(.vertical, 20)
                        } else if friendSuggestions.isEmpty {
                            HStack {
                                Spacer()
                                VStack(spacing: 8) {
                                    Image(systemName: "person.2.slash")
                                        .font(.system(size: 32))
                                        .foregroundColor(.gray)
                                    
                                    Text("No suggestions available")
                                        .font(.body)
                                        .foregroundColor(.gray)
                                    
                                    Text("Add some friends first to see mutual connections")
                                        .font(.caption)
                                        .foregroundColor(.gray)
                                        .multilineTextAlignment(.center)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 20)
                        } else {
                            VStack(spacing: 12) {
                                ForEach(friendSuggestions) { suggestion in
                                    FriendSuggestionRow(
                                        user: suggestion,
                                        onSendRequest: {
                                            sendFriendRequestToSuggestion(suggestion)
                                        }
                                    )
                                    .contentShape(Rectangle())
                                    .onTapGesture { presentUserSheet(suggestion.id) }
                                }
                            }
                        }
                    }
                }
            } else if isSearching {
                HStack {
                    Spacer()
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    Text("Searching...")
                        .foregroundColor(.gray)
                    Spacer()
                }
                .padding(.top, 40)
            } else if searchResults.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 48))
                        .foregroundColor(.gray)
                    
                    Text("No results found")
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                    
                    Text("Try searching for different keywords or check the spelling.")
                        .font(.body)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
                .padding(.top, 60)
            }
        }
    }
    
    @ViewBuilder
    private func RequestsTabContent() -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if isLoadingRequests {
                HStack {
                    Spacer()
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    Spacer()
                }
                .padding()
            } else if pendingRequests.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "person.2.slash")
                        .font(.system(size: 48))
                        .foregroundColor(.gray)
                    
                    Text("No Friend Requests")
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                    
                    Text("When someone sends you a friend request, it will appear here.")
                        .font(.body)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
                .padding(.top, 60)
            } else {
                Text("FRIEND REQUESTS (\(pendingRequests.count))")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                
                ForEach(Array(pendingRequests.enumerated()), id: \.offset) { index, requestData in
                    let (request, user) = requestData
                    FriendRequestRow(
                        user: user,
                        request: request,
                        onAccept: {
                            acceptFriendRequest(request: request, at: index)
                        },
                        onDecline: {
                            declineFriendRequest(request: request, at: index)
                        }
                    )
                    .contentShape(Rectangle())
                    .onTapGesture { presentUserSheet(user.id) }
                }
            }
        }
    }
    
    @ViewBuilder
    private func FriendsTabContent() -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if isLoadingFriends {
                HStack {
                    Spacer()
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    Spacer()
                }
                .padding()
            } else if friends.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "person.2")
                        .font(.system(size: 48))
                        .foregroundColor(.gray)
                    
                    Text("No Friends Yet")
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                    
                    Text("Add friends to see their visions and share yours with them.")
                        .font(.body)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
                .padding(.top, 60)
            } else {
                Text("YOUR FRIENDS (\(friends.count))")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                
                ForEach(Array(friends.enumerated()), id: \.offset) { index, friend in
                    FriendsListRow(
                        friend: friend,
                        onRemove: {
                            removeFriend(friend: friend, at: index)
                        }
                    )
                    .contentShape(Rectangle())
                    .onTapGesture { presentUserSheet(friend.id) }
                }
            }
        }
    }
    
    // MARK: - Functions
    private func navigateToUser(_ userIdString: String) {
        if let uid = UUID(uuidString: userIdString) {
            navPath.append(FriendsRoute.publicProfile(uid))
        }
    }

    private func presentUserSheet(_ userIdString: String) {
        if let uid = UUID(uuidString: userIdString) {
            sheetUser = IdentUUID(id: uid)
        }
    }
    
    private func searchUsers() {
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            searchResults = []
            return
        }
        
        isSearching = true
        supabaseManager.searchUsers(query: searchText) { results, error in
            DispatchQueue.main.async {
                self.isSearching = false
                if let results = results {
                    self.searchResults = results
                } else if let error = error {
                    self.alertMessage = "Search failed: \(error)"
                    self.showingAlert = true
                }
            }
        }
    }
    
    private func sendFriendRequest(to user: SupabaseManager.UserSearchResult) {
        supabaseManager.sendFriendRequest(to: user.id) { success, error in
            DispatchQueue.main.async {
                if success {
                    self.sentRequests.insert(user.id)
                    self.alertMessage = "Friend request sent to \(user.username)!"
                    self.showingAlert = true
                } else {
                    self.alertMessage = "Failed to send request: \(error ?? "unknown")"
                    self.showingAlert = true
                }
            }
        }
    }
    
    private func sendFriendRequestToSuggestion(_ suggestion: DiscoveryManager.EnhancedUserSearchResult) {
        supabaseManager.sendFriendRequest(to: suggestion.id) { success, error in
            DispatchQueue.main.async {
                if success {
                    self.sentRequests.insert(suggestion.id)
                    self.alertMessage = "Friend request sent to \(suggestion.username)!"
                    self.showingAlert = true
                } else {
                    self.alertMessage = "Failed to send request: \(error ?? "unknown")"
                    self.showingAlert = true
                }
            }
        }
    }
    
    private func loadPendingRequests() {
        isLoadingRequests = true
        supabaseManager.fetchPendingFriendRequestsWithDetails { pairs, error in
            DispatchQueue.main.async {
                self.isLoadingRequests = false
                if let pairs = pairs {
                    self.pendingRequests = pairs
                } else if let error = error {
                    self.alertMessage = "Failed to load requests: \(error)"
                    self.showingAlert = true
                }
            }
        }
    }
    
    private func loadFriends() {
        isLoadingFriends = true
        supabaseManager.fetchFriends { friends, error in
            DispatchQueue.main.async {
                self.isLoadingFriends = false
                if let friends = friends {
                    self.friends = friends
                } else if let error = error {
                    self.alertMessage = "Failed to load friends: \(error)"
                    self.showingAlert = true
                }
            }
        }
    }
    
    private func loadFriendSuggestions() {
        isLoadingSuggestions = true
        // Fallback: use enhanced search with a common character to surface users
        discoveryManager.searchUsersEnhanced(query: "a") { results, error in
            DispatchQueue.main.async {
                self.isLoadingSuggestions = false
                if let results = results {
                    // Map EnhancedUserSearchResult to our suggestions model
                    self.friendSuggestions = results
                } else if let error = error {
                    self.alertMessage = "Failed to load suggestions: \(error)"
                    self.showingAlert = true
                }
            }
        }
    }
    
    private func acceptFriendRequest(request: SupabaseManager.FriendRequest, at index: Int) {
        guard let requestId = request.id else { return }
        supabaseManager.acceptFriendRequest(requestId: requestId) { success, error in
            DispatchQueue.main.async {
                if success {
                    self.pendingRequests.remove(at: index)
                } else if let error = error {
                    self.alertMessage = "Failed to accept: \(error)"
                    self.showingAlert = true
                }
            }
        }
    }
    
    private func declineFriendRequest(request: SupabaseManager.FriendRequest, at index: Int) {
        guard let requestId = request.id else { return }
        supabaseManager.declineFriendRequest(requestId: requestId) { success, error in
            DispatchQueue.main.async {
                if success {
                    self.pendingRequests.remove(at: index)
                } else if let error = error {
                    self.alertMessage = "Failed to decline: \(error)"
                    self.showingAlert = true
                }
            }
        }
    }
    
    private func removeFriend(friend: SupabaseManager.UserSearchResult, at index: Int) {
        supabaseManager.removeFriend(friendUserId: friend.id) { success, error in
            DispatchQueue.main.async {
                if success {
                    // Remove from friends list
                    self.friends.remove(at: index)
                    self.alertMessage = "Removed \(friend.username) from friends"
                    self.showingAlert = true
                } else {
                    self.alertMessage = error ?? "Failed to remove friend"
                    self.showingAlert = true
                }
            }
        }
    }
}

// MARK: - User Search Result Row
struct UserSearchResultRow: View {
    let user: SupabaseManager.UserSearchResult
    let isRequestSent: Bool
    let onSendRequest: () -> Void
    
    var body: some View {
        HStack(spacing: 16) {
            // Profile image
            if let urlStr = user.profile_image_url {
                let t = SupabaseImageURL.transformed(urlStr, width: 50, quality: 75, resize: "cover", format: "webp")
                AsyncImage(url: URL(string: t)) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Color.gray.opacity(0.3)
                        .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                }
                .frame(width: 50, height: 50)
                .clipShape(Circle())
            } else {
                Color.gray.opacity(0.3)
                    .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
            }
            
            // Text
            VStack(alignment: .leading, spacing: 4) {
                Text(user.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                
                Text("@\(user.username)")
                    .font(.system(size: 14))
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            // Action button
            Button(action: onSendRequest) {
                Text(buttonText)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(buttonColor)
                    .cornerRadius(20)
            }
            .disabled(isButtonDisabled)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
    
    private var buttonText: String {
        if isRequestSent {
            return "SENT"
        }
        
        switch user.friendRequestStatus {
        case .pending:
            return "PENDING"
        case .accepted:
            return "FRIENDS"
        case .sentRequest:
            return "SENT"
        default:
            return "ADD"
        }
    }
    
    private var buttonColor: Color {
        if isRequestSent {
            return Color.green.opacity(0.6)
        }
        
        switch user.friendRequestStatus {
        case .pending:
            return Color.orange.opacity(0.6)
        case .accepted:
            return Color.green.opacity(0.6)
        case .sentRequest:
            return Color.green.opacity(0.6)
        default:
            return Color(.systemGray5).opacity(0.5)
        }
    }
    
    private var isButtonDisabled: Bool {
        if isRequestSent {
            return true
        }
        
        switch user.friendRequestStatus {
        case .pending, .accepted, .sentRequest:
            return true
        default:
            return false
        }
    }
}

// MARK: - Share Invite Card
struct ShareInviteCardView: View {
    var body: some View {
        HStack(spacing: 16) {
            // Profile image
            ZStack {
                // Background gradient similar to the beach scene
                Circle()
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [.orange.opacity(0.6), .blue.opacity(0.6)]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 50, height: 50)
                
                // User silhouette
                Image(systemName: "person.fill")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 20)
                    .foregroundColor(.white)
            }
            
            // Text
            VStack(alignment: .leading, spacing: 4) {
                Text("Add friends to your tunnelvision")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                
                Text("vision.tv/pukhadavid")
                    .font(.system(size: 14))
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            // Share button
            Button(action: {
                // Handle share action
            }) {
                Image(systemName: "square.and.arrow.up")
                    .font(.title2)
                    .foregroundColor(.white)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(.systemGray6).opacity(0.2))
        .cornerRadius(16)
        .padding(.horizontal, 16)
    }
}

// MARK: - Friend Request Row
struct FriendRequestRow: View {
    let user: SupabaseManager.UserSearchResult
    let request: SupabaseManager.FriendRequest
    let onAccept: () -> Void
    let onDecline: () -> Void
    
    var body: some View {
        HStack(spacing: 16) {
            // Profile image
            if let urlStr = user.profile_image_url, let url = URL(string: urlStr) {
                AsyncImage(url: url) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Color.gray.opacity(0.3)
                        .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                }
                .frame(width: 50, height: 50)
                .clipShape(Circle())
            } else {
                Color.gray.opacity(0.3)
                    .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
            }
            
            // Text
            VStack(alignment: .leading, spacing: 4) {
                Text(user.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                
                Text("@\(user.username)")
                    .font(.system(size: 14))
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            // Action buttons
            Button(action: onAccept) {
                Text("ACCEPT")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Color.green.opacity(0.6))
                    .cornerRadius(20)
            }
            
            Button(action: onDecline) {
                Text("DECLINE")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Color.red.opacity(0.6))
                    .cornerRadius(20)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

// MARK: - Friend Row
struct FriendsListRow: View {
    let friend: SupabaseManager.UserSearchResult
    let onRemove: () -> Void
    
    var body: some View {
        HStack(spacing: 16) {
            // Profile image
            if let urlStr = friend.profile_image_url {
                let t = SupabaseImageURL.transformed(urlStr, width: 50, quality: 75, resize: "cover", format: "webp")
                AsyncImage(url: URL(string: t)) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Color.gray.opacity(0.3)
                        .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                }
                .frame(width: 50, height: 50)
                .clipShape(Circle())
            } else {
                Color.gray.opacity(0.3)
                    .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
            }
            
            // Text
            VStack(alignment: .leading, spacing: 4) {
                Text(friend.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                
                Text("@\(friend.username)")
                    .font(.system(size: 14))
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            // Action button
            Button(action: onRemove) {
                Text("REMOVE")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Color.red.opacity(0.6))
                    .cornerRadius(20)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

// MARK: - Friend Suggestion Row
struct FriendSuggestionRow: View {
    let user: DiscoveryManager.EnhancedUserSearchResult
    let onSendRequest: () -> Void
    
    var body: some View {
        HStack(spacing: 16) {
            // Profile image
            if let urlStr = user.profile_image_url {
                let t = SupabaseImageURL.transformed(urlStr, width: 120, quality: 75, resize: "cover", format: "webp")
                AsyncImage(url: URL(string: t)) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Color.gray.opacity(0.3)
                        .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                }
                .frame(width: 50, height: 50)
                .clipShape(Circle())
            } else {
                Color.gray.opacity(0.3)
                    .overlay(Image(systemName: "person.fill").foregroundColor(.white))
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
            }
            
            // User Info
            VStack(alignment: .leading, spacing: 4) {
                Text(user.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                
                Text("@\(user.username)")
                    .font(.system(size: 14))
                    .foregroundColor(.gray)
                
                // Mutual friends indicator
                if let mutualCount = user.mutual_friends_count, mutualCount > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "person.2")
                            .font(.caption)
                            .foregroundColor(.blue)
                        
                        Text("\(mutualCount) mutual friend\(mutualCount == 1 ? "" : "s")")
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                }
            }
            
            Spacer()
            
            // Add Friend Button
            Button(action: onSendRequest) {
                Text("ADD")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Color.blue.opacity(0.8))
                    .cornerRadius(20)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

// MARK: - Previews
struct FriendsView_Previews: PreviewProvider {
    static var previews: some View {
        FriendsView()
    }
}

// MARK: - Tab Button
struct FriendsTabButton: View {
    let title: String
    let isSelected: Bool
    let requestCount: Int?
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? .white : .gray)
                
                if let count = requestCount, count > 0 {
                    Text("\(count)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange)
                        .clipShape(Capsule())
                }
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(
                Rectangle()
                    .fill(isSelected ? Color.white.opacity(0.1) : Color.clear)
                    .cornerRadius(8)
            )
        }
    }
} 