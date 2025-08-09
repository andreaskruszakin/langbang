import SwiftUI

struct DiscoveryView: View {
    @StateObject private var discoveryManager = DiscoveryManager.shared
    @StateObject private var supabaseManager = SupabaseManager.shared
    
    // Search state
    @State private var searchText = ""
    @State private var searchResults: [DiscoveryManager.EnhancedUserSearchResult] = []
    @State private var isSearching = false
    
    // Discovery content state
    @State private var trendingPosts: [DiscoveryManager.TrendingPost] = []
    @State private var trendingVisions: [DiscoveryManager.TrendingVision] = []
    @State private var friendSuggestions: [DiscoveryManager.EnhancedUserSearchResult] = []
    
    // UI state
    @State private var selectedTab = 0 // 0: Discover, 1: Search, 2: Trending
    @State private var showingUserProfile = false
    @State private var selectedUser: DiscoveryManager.EnhancedUserSearchResult?
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                HStack {
                    Text("Discover")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    Button(action: {
                        // Advanced search filters
                    }) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.title3)
                            .foregroundColor(.white)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 16)
                
                // Search Bar (always visible)
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.gray)
                        .font(.system(size: 16))
                    
                    TextField("Search users, visions, or content", text: $searchText)
                        .foregroundColor(.white)
                        .font(.system(size: 16))
                        .onSubmit {
                            performSearch()
                        }
                        .onChange(of: searchText) { _, newValue in
                            if newValue.isEmpty {
                                searchResults = []
                                selectedTab = 0 // Return to discover tab
                            } else if newValue.count >= 2 {
                                selectedTab = 1 // Switch to search tab
                                // Debounce search
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                    if searchText == newValue {
                                        performSearch()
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
                .padding(.horizontal)
                .padding(.top, 16)
                
                // Tab Selector
                HStack(spacing: 0) {
                    DiscoveryTabButton(
                        title: "Discover",
                        isSelected: selectedTab == 0,
                        action: { selectedTab = 0 }
                    )
                    
                    DiscoveryTabButton(
                        title: "Search",
                        isSelected: selectedTab == 1,
                        action: { selectedTab = 1 }
                    )
                    
                    DiscoveryTabButton(
                        title: "Trending",
                        isSelected: selectedTab == 2,
                        action: { selectedTab = 2 }
                    )
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 8)
                
                // Content based on selected tab
                ScrollView {
                    VStack(spacing: 20) {
                        switch selectedTab {
                        case 0:
                            DiscoverTabContent()
                        case 1:
                            SearchTabContent()
                        case 2:
                            TrendingTabContent()
                        default:
                            DiscoverTabContent()
                        }
                        
                        Spacer(minLength: 100)
                    }
                    .padding(.top, 16)
                }
            }
        }
        .onAppear {
            loadDiscoveryContent()
        }
        .refreshable {
            loadDiscoveryContent()
        }
        .sheet(isPresented: $showingUserProfile) {
            if let user = selectedUser {
                UserProfileSheet(user: user)
            }
        }
    }
    
    // MARK: - Tab Contents
    
    @ViewBuilder
    private func DiscoverTabContent() -> some View {
        VStack(spacing: 24) {
            // Friend Suggestions Section
            if !friendSuggestions.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("People You May Know")
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        
                        Spacer()
                        
                        Button("See All") {
                            // Navigate to full suggestions view
                        }
                        .font(.caption)
                        .foregroundColor(.blue)
                    }
                    .padding(.horizontal)
                    
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            ForEach(friendSuggestions) { user in
                                FriendSuggestionCard(user: user) {
                                    sendFriendRequest(to: user)
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                }
            }
            
            // Trending Visions Section
            if !trendingVisions.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Trending Visions")
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        
                        Spacer()
                        
                        Button("Explore All") {
                            selectedTab = 2
                        }
                        .font(.caption)
                        .foregroundColor(.blue)
                    }
                    .padding(.horizontal)
                    
                    LazyVGrid(columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ], spacing: 16) {
                        ForEach(Array(trendingVisions.prefix(4))) { vision in
                            TrendingVisionCard(vision: vision) {
                                // Handle vision tap - could create post or explore
                                print("Tapped trending vision: \(vision.identity)")
                            }
                        }
                    }
                    .padding(.horizontal)
                }
            }
            
            // Recent Activity Preview
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Recent Activity")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    Button("View All") {
                        // Navigate to home or activity feed
                        NotificationCenter.default.post(name: NSNotification.Name("NavigateToHome"), object: nil)
                    }
                    .font(.caption)
                    .foregroundColor(.blue)
                }
                .padding(.horizontal)
                
                // Show preview of recent trending posts
                if !trendingPosts.isEmpty {
                    LazyVStack(spacing: 12) {
                        ForEach(Array(trendingPosts.prefix(3))) { post in
                            TrendingPostPreview(post: post)
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }
    
    @ViewBuilder
    private func SearchTabContent() -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if searchText.isEmpty {
                // Recent searches or suggestions when no search query
                VStack(spacing: 24) {
                    Text("Start typing to search for users, visions, or content")
                        .font(.body)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                        .padding(.top, 40)
                    
                    // Quick search suggestions
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Quick Search")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding(.horizontal)
                        
                        QuickSearchButton(title: "Popular Users", icon: "person.2") {
                            searchText = "popular"
                            performSearch()
                        }
                        
                        QuickSearchButton(title: "Trending Visions", icon: "eye") {
                            selectedTab = 2
                        }
                        
                        QuickSearchButton(title: "Recent Posts", icon: "photo") {
                            searchText = "recent"
                            performSearch()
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
            } else {
                // Search Results
                VStack(alignment: .leading, spacing: 16) {
                    Text("\(searchResults.count) result\(searchResults.count == 1 ? "" : "s") for '\(searchText)'")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal)
                    
                    LazyVStack(spacing: 12) {
                        ForEach(searchResults) { user in
                            EnhancedUserSearchRow(user: user) {
                                selectedUser = user
                                showingUserProfile = true
                            } onSendRequest: {
                                sendFriendRequest(to: user)
                            }
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }
    
    @ViewBuilder
    private func TrendingTabContent() -> some View {
        VStack(alignment: .leading, spacing: 24) {
            // Trending Posts Section
            if !trendingPosts.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Trending Posts")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal)
                    
                    LazyVStack(spacing: 16) {
                        ForEach(trendingPosts) { post in
                            TrendingPostCard(post: post)
                        }
                    }
                    .padding(.horizontal)
                }
            }
            
            // Trending Visions Section
            if !trendingVisions.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Trending Visions")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal)
                    
                    LazyVStack(spacing: 12) {
                        ForEach(trendingVisions) { vision in
                            TrendingVisionRow(vision: vision) {
                                // Handle vision selection
                                print("Selected trending vision: \(vision.identity)")
                            }
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func performSearch() {
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            searchResults = []
            return
        }
        
        isSearching = true
        
        discoveryManager.searchUsersEnhanced(query: searchText) { [self] results, error in
            DispatchQueue.main.async {
                self.isSearching = false
                
                if let results = results {
                    self.searchResults = results
                } else if let error = error {
                    print("❌ Search error: \(error)")
                    // Could show error message to user
                }
            }
        }
    }
    
    private func loadDiscoveryContent() {
        // Load friend suggestions
        discoveryManager.getFriendSuggestions { [self] suggestions, error in
            DispatchQueue.main.async {
                if let suggestions = suggestions {
                    self.friendSuggestions = suggestions
                }
            }
        }
        
        // Load trending content
        discoveryManager.fetchTrendingPosts { [self] posts, error in
            DispatchQueue.main.async {
                if let posts = posts {
                    self.trendingPosts = posts
                }
            }
        }
        
        discoveryManager.fetchTrendingVisions { [self] visions, error in
            DispatchQueue.main.async {
                if let visions = visions {
                    self.trendingVisions = visions
                }
            }
        }
    }
    
    private func sendFriendRequest(to user: DiscoveryManager.EnhancedUserSearchResult) {
        supabaseManager.sendFriendRequest(to: user.id) { success, error in
            DispatchQueue.main.async {
                if success {
                    // Update the user's friend status in the UI
                    if let index = searchResults.firstIndex(where: { $0.id == user.id }) {
                        var updatedUser = searchResults[index]
                        // Create a new user with updated friend status - note this is a simplified approach
                        // In a real implementation, you'd want to update the friend_status property
                        print("✅ Friend request sent to \(user.username)")
                    }
                    
                    if let index = friendSuggestions.firstIndex(where: { $0.id == user.id }) {
                        friendSuggestions.remove(at: index)
                    }
                } else if let error = error {
                    print("❌ Failed to send friend request: \(error)")
                }
            }
        }
    }
}

#Preview {
    DiscoveryView()
} 