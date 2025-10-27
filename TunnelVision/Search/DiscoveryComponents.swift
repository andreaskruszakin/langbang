import SwiftUI

// MARK: - Tab Components

struct DiscoveryTabButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(isSelected ? .white : .gray)
                
                // Selection indicator
                Rectangle()
                    .fill(isSelected ? Color.white : Color.clear)
                    .frame(height: 2)
                    .animation(.easeInOut(duration: 0.2), value: isSelected)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Search Components

struct QuickSearchButton: View {
    let title: String
    let icon: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundColor(.blue)
                    .frame(width: 30)
                
                Text(title)
                    .font(.body)
                    .foregroundColor(.white)
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
            .background(Color(.systemGray6).opacity(0.2))
            .cornerRadius(8)
            .padding(.horizontal)
        }
    }
}

struct EnhancedUserSearchRow: View {
    let user: DiscoveryManager.EnhancedUserSearchResult
    let onTap: () -> Void
    let onSendRequest: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                // Profile Image
                let t = SupabaseImageURL.transformed(user.profile_image_url ?? "", width: 50, quality: 75, resize: "cover", format: "webp")
                AsyncImage(url: URL(string: t)) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                        .overlay(
                            Image(systemName: "person.fill")
                                .foregroundColor(.gray)
                        )
                }
                .frame(width: 50, height: 50)
                .clipShape(Circle())
                
                // User Info
                VStack(alignment: .leading, spacing: 4) {
                    Text(user.displayName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                    
                    Text("@\(user.username)")
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                    
                    // Additional info
                    if let mutualFriends = user.mutual_friends_count, mutualFriends > 0 {
                        HStack(spacing: 4) {
                            Image(systemName: "person.2")
                                .font(.caption)
                                .foregroundColor(.blue)
                            
                            Text("\(mutualFriends) mutual friend\(mutualFriends == 1 ? "" : "s")")
                                .font(.caption)
                                .foregroundColor(.blue)
                        }
                    }
                }
                
                Spacer()
                
                // Friend Status Button
                FriendStatusButton(
                    status: user.friend_status,
                    onSendRequest: onSendRequest
                )
            }
            .padding(.vertical, 8)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct FriendStatusButton: View {
    let status: DiscoveryManager.EnhancedUserSearchResult.FriendStatus
    let onSendRequest: () -> Void
    
    var body: some View {
        switch status {
        case .none:
            Button(action: onSendRequest) {
                Text("Add Friend")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.blue)
                    .cornerRadius(16)
            }
            
        case .pending:
            Text("Requested")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.gray)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.gray.opacity(0.3))
                .cornerRadius(16)
            
        case .sent_request:
            Text("Pending")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.orange)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.orange.opacity(0.2))
                .cornerRadius(16)
            
        case .accepted:
            HStack(spacing: 4) {
                Image(systemName: "checkmark")
                    .font(.caption)
                Text("Friends")
                    .font(.caption)
                    .fontWeight(.semibold)
            }
            .foregroundColor(.green)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.green.opacity(0.2))
            .cornerRadius(16)
        }
    }
}

// MARK: - Friend Suggestion Components

struct FriendSuggestionCard: View {
    let user: DiscoveryManager.EnhancedUserSearchResult
    let onAddFriend: () -> Void
    
    var body: some View {
        VStack(spacing: 12) {
            // Profile Image
            let t = SupabaseImageURL.transformed(user.profile_image_url ?? "", width: 70, quality: 75, resize: "cover", format: "webp")
            AsyncImage(url: URL(string: t)) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Circle()
                    .fill(Color.gray.opacity(0.3))
                    .overlay(
                        Image(systemName: "person.fill")
                            .foregroundColor(.gray)
                    )
            }
            .frame(width: 70, height: 70)
            .clipShape(Circle())
            
            // User Info
            VStack(spacing: 4) {
                Text(user.displayName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                Text("@\(user.username)")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
                    .lineLimit(1)
                
                if let mutualFriends = user.mutual_friends_count, mutualFriends > 0 {
                    Text("\(mutualFriends) mutual")
                        .font(.system(size: 10))
                        .foregroundColor(.blue)
                }
            }
            
            // Add Friend Button
            Button(action: onAddFriend) {
                Text("Add Friend")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.blue)
                    .cornerRadius(12)
            }
        }
        .frame(width: 120)
        .padding(12)
        .background(Color(.systemGray6).opacity(0.2))
        .cornerRadius(12)
    }
}

// MARK: - Vision Components

struct TrendingVisionCard: View {
    let vision: DiscoveryManager.TrendingVision
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                // Vision Identity
                Text(vision.identity)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                
                // Description
                if let description = vision.description {
                    Text(description)
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                        .lineLimit(3)
                }
                
                Spacer()
                
                // Stats
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(vision.recent_posts_count)")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                        
                        Text("recent")
                            .font(.system(size: 10))
                            .foregroundColor(.gray)
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(vision.posts_count)")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                        
                        Text("total")
                            .font(.system(size: 10))
                            .foregroundColor(.gray)
                    }
                }
            }
            .padding(12)
            .frame(height: 120)
            .background(
                LinearGradient(
                    colors: [Color.blue.opacity(0.3), Color.purple.opacity(0.3)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .cornerRadius(12)
        }
    }
}

struct TrendingVisionRow: View {
    let vision: DiscoveryManager.TrendingVision
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                // Vision Icon/Image placeholder
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.blue, Color.purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 50, height: 50)
                    .overlay(
                        Image(systemName: "eye")
                            .font(.title3)
                            .foregroundColor(.white)
                    )
                
                // Vision Info
                VStack(alignment: .leading, spacing: 4) {
                    Text(vision.identity)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                    
                    if let description = vision.description {
                        Text(description)
                            .font(.system(size: 14))
                            .foregroundColor(.gray)
                            .lineLimit(2)
                    }
                    
                    HStack(spacing: 12) {
                        Text("\(vision.recent_posts_count) recent")
                            .font(.caption)
                            .foregroundColor(.blue)
                        
                        Text("\(vision.posts_count) total")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                }
                
                Spacer()
                
                // Trending indicator
                if vision.recent_posts_count > 5 {
                    VStack {
                        Image(systemName: "flame.fill")
                            .font(.caption)
                            .foregroundColor(.orange)
                        
                        Text("Trending")
                            .font(.system(size: 8))
                            .foregroundColor(.orange)
                    }
                }
            }
            .padding(.vertical, 8)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Post Components

struct TrendingPostCard: View {
    let post: DiscoveryManager.TrendingPost
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Author info
            HStack(spacing: 8) {
                let t = SupabaseImageURL.transformed(post.author_profile_image ?? "", width: 30, quality: 75, resize: "cover", format: "webp")
                AsyncImage(url: URL(string: t)) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                        .overlay(
                            Image(systemName: "person.fill")
                                .foregroundColor(.gray)
                        )
                }
                .frame(width: 30, height: 30)
                .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(post.author_display_name ?? "Unknown User")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                    
                    Text(post.created_at.timeAgoDisplay())
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
                
                Spacer()
                
                // Engagement score
                if let score = post.engagement_score {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.caption)
                            .foregroundColor(.orange)
                        
                        Text("\(Int(score))")
                            .font(.caption)
                            .foregroundColor(.orange)
                    }
                }
            }
            
            // BeReal-style image display
            HStack(spacing: 8) {
                // Back camera image (larger)
                let tBack = SupabaseImageURL.transformed(post.image_url_back, width: 600, quality: 70, resize: "cover", format: "webp")
                AsyncImage(url: URL(string: tBack)) { image in
                    image
                        .resizable()
                        .aspectRatio(3/4, contentMode: .fill)
                } placeholder: {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                        .aspectRatio(3/4, contentMode: .fit)
                }
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                
                // Front camera image (smaller, overlaid)
                let tFront = SupabaseImageURL.transformed(post.image_url_front, width: 120, quality: 70, resize: "cover", format: "webp")
                AsyncImage(url: URL(string: tFront)) { image in
                    image
                        .resizable()
                        .aspectRatio(3/4, contentMode: .fill)
                } placeholder: {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                        .aspectRatio(3/4, contentMode: .fit)
                }
                .frame(width: 80)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.black, lineWidth: 2)
                )
            }
            .frame(height: 200)
            
            // Caption
            if let caption = post.caption, !caption.isEmpty {
                Text(caption)
                    .font(.system(size: 14))
                    .foregroundColor(.white)
                    .lineLimit(3)
            }
        }
        .padding(12)
        .background(Color(.systemGray6).opacity(0.1))
        .cornerRadius(12)
    }
}

struct TrendingPostPreview: View {
    let post: DiscoveryManager.TrendingPost
    
    var body: some View {
        HStack(spacing: 12) {
            // Thumbnail image
            let t1 = SupabaseImageURL.transformed(post.image_url_back, width: 120, quality: 65, resize: "cover", format: "webp")
            AsyncImage(url: URL(string: t1)) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
            }
            .frame(width: 60, height: 60)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            
            // Post info
            VStack(alignment: .leading, spacing: 4) {
                Text(post.author_display_name ?? "Unknown User")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                
                if let caption = post.caption, !caption.isEmpty {
                    Text(caption)
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                        .lineLimit(2)
                } else {
                    Text("No caption")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                        .italic()
                }
                
                Text(post.created_at.timeAgoDisplay())
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            // Engagement indicator
            if let score = post.engagement_score {
                VStack(spacing: 2) {
                    Image(systemName: "flame.fill")
                        .font(.caption)
                        .foregroundColor(.orange)
                    
                    Text("\(Int(score))")
                        .font(.system(size: 10))
                        .foregroundColor(.orange)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - User Profile Sheet

struct UserProfileSheet: View {
    let user: DiscoveryManager.EnhancedUserSearchResult
    @Environment(\.presentationMode) var presentationMode
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                
                VStack(spacing: 20) {
                    // Profile Image
            let t2 = SupabaseImageURL.transformed(user.profile_image_url ?? "", width: 120, quality: 75, resize: "cover", format: "webp")
            AsyncImage(url: URL(string: t2)) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Circle()
                            .fill(Color.gray.opacity(0.3))
                            .overlay(
                                Image(systemName: "person.fill")
                                    .font(.system(size: 40))
                                    .foregroundColor(.gray)
                            )
                    }
                    .frame(width: 120, height: 120)
                    .clipShape(Circle())
                    
                    // User Info
                    VStack(spacing: 8) {
                        Text(user.displayName)
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        
                        Text("@\(user.username)")
                            .font(.body)
                            .foregroundColor(.gray)
                        
                        if let mutualFriends = user.mutual_friends_count, mutualFriends > 0 {
                            Text("\(mutualFriends) mutual friend\(mutualFriends == 1 ? "" : "s")")
                                .font(.caption)
                                .foregroundColor(.blue)
                        }
                    }
                    
                    // Friend Status
                    FriendStatusButton(status: user.friend_status) {
                        // Send friend request
                        SupabaseManager.shared.sendFriendRequest(to: user.id) { success, error in
                            if success {
                                presentationMode.wrappedValue.dismiss()
                            }
                        }
                    }
                    
                    Spacer()
                }
                .padding()
            }
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(
                trailing: Button("Done") {
                    presentationMode.wrappedValue.dismiss()
                }
                .foregroundColor(.white)
            )
        }
    }
}

// MARK: - Extensions

extension Date {
    func timeAgoDisplay() -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: self, relativeTo: Date())
    }
} 