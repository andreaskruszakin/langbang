import SwiftUI

struct AddFriendsView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @State private var searchText = ""
    @State private var isSearching = false
    @State private var showError = false
    @State private var errorMessage = ""
    
    // Dummy list of friends for demonstration
    @State private var suggestedFriends = [
        Friend(id: "1", username: "john_doe", displayName: "John Doe", isFollowing: false),
        Friend(id: "2", username: "jane_smith", displayName: "Jane Smith", isFollowing: false),
        Friend(id: "3", username: "alex_cool", displayName: "Alex Cool", isFollowing: false),
        Friend(id: "4", username: "sarah_jones", displayName: "Sarah Jones", isFollowing: false),
        Friend(id: "5", username: "mike_wilson", displayName: "Mike Wilson", isFollowing: false)
    ]
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // App title and back button
                HStack {
                    Spacer()
                    
                    Text("TUNNELVISION")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    
                    Spacer()
                }
                .padding(.top, 50)
                
                Spacer().frame(height: 30)
                
                // Title
                Text("Add your friends")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 10)
                
                // Subtitle
                Text("Find people you know on TunnelVision")
                    .font(.system(size: 16))
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 30)
                
                // Search box
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.gray)
                    
                    TextField("Search", text: $searchText)
                        .foregroundColor(.white)
                    
                    if !searchText.isEmpty {
                        Button(action: {
                            searchText = ""
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.gray)
                        }
                    }
                }
                .padding()
                .background(Color.gray.opacity(0.2))
                .cornerRadius(10)
                .padding(.horizontal)
                .padding(.bottom, 20)
                
                // Friend list
                ScrollView {
                    LazyVStack(spacing: 15) {
                        ForEach(filteredFriends) { friend in
                            SignupFriendRow(friend: friend)
                        }
                    }
                    .padding(.horizontal)
                }
                
                Spacer()
                
                // Error message if any
                if showError {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .font(.system(size: 14))
                        .padding(.top, 16)
                }
                
                // Next button
                Button(action: {
                    // Complete the profile creation flow
                    authManager.completeProfileCreation()
                }) {
                    Text("Continue to TunnelVision")
                        .font(.headline)
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .cornerRadius(16)
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 20)
            }
            .padding(.bottom, 20)
        }
    }
    
    // Filter friends based on search text
    private var filteredFriends: [Friend] {
        if searchText.isEmpty {
            return suggestedFriends
        } else {
            return suggestedFriends.filter { friend in
                friend.username.lowercased().contains(searchText.lowercased()) ||
                friend.displayName.lowercased().contains(searchText.lowercased())
            }
        }
    }
}

// Friend model
struct Friend: Identifiable {
    let id: String
    let username: String
    let displayName: String
    var isFollowing: Bool
}

// Friend row (signup flow only) — renamed to avoid conflicts with Home components
struct SignupFriendRow: View {
    @State var friend: Friend
    
    var body: some View {
        HStack {
            // Avatar placeholder
            Circle()
                .fill(Color.gray.opacity(0.5))
                .frame(width: 50, height: 50)
            
            // User info
            VStack(alignment: .leading, spacing: 4) {
                Text(friend.displayName)
                    .font(.headline)
                    .foregroundColor(.white)
                
                Text("@\(friend.username)")
                    .font(.subheadline)
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            // Follow button
            Button(action: {
                friend.isFollowing.toggle()
            }) {
                Text(friend.isFollowing ? "Following" : "Follow")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(friend.isFollowing ? .black : .white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(friend.isFollowing ? Color.white : Color.clear)
                            .stroke(Color.white, lineWidth: friend.isFollowing ? 0 : 1)
                    )
            }
        }
        .padding(.vertical, 8)
    }
}

#Preview {
    AddFriendsView()
        .environmentObject(AuthFlowManager.shared)
}
