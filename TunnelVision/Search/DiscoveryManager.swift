import Foundation
import Supabase
import SwiftUI

public class DiscoveryManager: ObservableObject {
    public static let shared = DiscoveryManager()
    
    private let supabaseManager = SupabaseManager.shared
    @Published public var isLoading = false
    @Published public var error: String?
    
    private init() {}
    
    // MARK: - Enhanced User Search Models
    
    public struct EnhancedUserSearchResult: Codable, Identifiable {
        public let id: String
        public let username: String
        public let displayName: String
        public let profile_image_url: String?
        public let mutual_friends_count: Int?
        public let last_active: Date?
        public let friend_status: FriendStatus
        
        public enum FriendStatus: String, Codable {
            case none = "none"
            case pending = "pending"
            case accepted = "accepted"
            case sent_request = "sent_request"
        }
        
        public init(id: String, username: String, displayName: String, profile_image_url: String?, mutual_friends_count: Int?, last_active: Date?, friend_status: FriendStatus) {
            self.id = id
            self.username = username
            self.displayName = displayName
            self.profile_image_url = profile_image_url
            self.mutual_friends_count = mutual_friends_count
            self.last_active = last_active
            self.friend_status = friend_status
        }
    }
    
    // MARK: - Content Discovery Models
    
    public struct TrendingPost: Codable, Identifiable {
        public let id: UUID
        public let user_id: UUID
        public let vision_id: UUID
        public let image_url_back: String
        public let image_url_front: String
        public let caption: String?
        public let created_at: Date
        public let engagement_score: Double?
        public let author_username: String?
        public let author_display_name: String?
        public let author_profile_image: String?
        public let vision_identity: String?
        
        public init(id: UUID, user_id: UUID, vision_id: UUID, image_url_back: String, image_url_front: String, caption: String?, created_at: Date, engagement_score: Double?, author_username: String?, author_display_name: String?, author_profile_image: String?, vision_identity: String?) {
            self.id = id
            self.user_id = user_id
            self.vision_id = vision_id
            self.image_url_back = image_url_back
            self.image_url_front = image_url_front
            self.caption = caption
            self.created_at = created_at
            self.engagement_score = engagement_score
            self.author_username = author_username
            self.author_display_name = author_display_name
            self.author_profile_image = author_profile_image
            self.vision_identity = vision_identity
        }
    }
    
    public struct TrendingVision: Codable, Identifiable {
        public let id: UUID
        public let identity: String
        public let description: String?
        public let posts_count: Int
        public let recent_posts_count: Int
        public let category: String?
        public let created_at: Date
        
        public init(id: UUID, identity: String, description: String?, posts_count: Int, recent_posts_count: Int, category: String?, created_at: Date) {
            self.id = id
            self.identity = identity
            self.description = description
            self.posts_count = posts_count
            self.recent_posts_count = recent_posts_count
            self.category = category
            self.created_at = created_at
        }
    }
    
    // MARK: - Enhanced User Search
    
    /// Enhanced user search with fuzzy matching and ranking
    public func searchUsersEnhanced(query: String, completion: @escaping ([EnhancedUserSearchResult]?, String?) -> Void) {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion([], nil)
            return
        }
        
        print("🔍 Enhanced search for: '\(query)'")
        isLoading = true
        
        Task {
            do {
                // Search by both username and display name with fuzzy matching
                let response = try await self.supabaseManager.client.from("user_profiles")
                    .select("""
                        id,
                        username,
                        displayName,
                        profile_image_url,
                        created_at
                    """)
                    .or("username.ilike.%\(query)%,displayName.ilike.%\(query)%")
                    .limit(50)
                    .execute()
                
                if response.status == 200 {
                    let decoder = JSONDecoder()
                    decoder.dateDecodingStrategy = .custom { decoder in
                        let container = try decoder.singleValueContainer()
                        let dateString = try container.decode(String.self)
                        
                        let formatters = [
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            ISO8601DateFormatter()
                        ]
                        
                        for formatter in formatters {
                            if let iso8601Formatter = formatter as? ISO8601DateFormatter {
                                if let date = iso8601Formatter.date(from: dateString) {
                                    return date
                                }
                            } else if let dateFormatter = formatter as? DateFormatter {
                                if let date = dateFormatter.date(from: dateString) {
                                    return date
                                }
                            }
                        }
                        
                        return Date()
                    }
                    
                    do {
                        let users = try decoder.decode([SupabaseManager.UserSearchResult].self, from: response.data)
                        
                        // Filter out current user and enhance results
                        let currentUserId = self.supabaseManager.currentUser?.id.description
                        let filteredUsers = users.filter { $0.id != currentUserId }
                        
                        // Convert to enhanced results with ranking
                        var enhancedResults: [EnhancedUserSearchResult] = []
                        
                        for user in filteredUsers {
                            // Check friend status
                            let friendStatus = await self.getFriendStatus(for: user.id)
                            
                            // Get mutual friends count (real implementation)
                            let mutualFriendsCount = await self.getMutualFriendsCount(for: user.id)
                            
                            let enhancedUser = EnhancedUserSearchResult(
                                id: user.id,
                                username: user.username,
                                displayName: user.displayName,
                                profile_image_url: user.profile_image_url,
                                mutual_friends_count: mutualFriendsCount,
                                last_active: nil,
                                friend_status: friendStatus
                            )
                            
                            enhancedResults.append(enhancedUser)
                        }
                        
                        // Sort by relevance (exact matches first, then partial matches)
                        enhancedResults.sort { first, second in
                            let firstExact = first.username.lowercased() == query.lowercased() || first.displayName.lowercased() == query.lowercased()
                            let secondExact = second.username.lowercased() == query.lowercased() || second.displayName.lowercased() == query.lowercased()
                            
                            if firstExact != secondExact {
                                return firstExact
                            }
                            
                            // Then by mutual friends
                            if let firstMutual = first.mutual_friends_count,
                               let secondMutual = second.mutual_friends_count,
                               firstMutual != secondMutual {
                                return firstMutual > secondMutual
                            }
                            
                            // Finally alphabetically
                            return first.username < second.username
                        }
                        
                        await MainActor.run {
                            self.isLoading = false
                            completion(enhancedResults, nil)
                        }
                        
                    } catch {
                        print("❌ Error decoding enhanced search results: \(error)")
                        await MainActor.run {
                            self.isLoading = false
                            completion([], nil)
                        }
                    }
                } else {
                    print("❌ Enhanced search failed")
                    await MainActor.run {
                        self.isLoading = false
                        completion(nil, "Search failed")
                    }
                }
            } catch {
                print("❌ Enhanced search error: \(error.localizedDescription)")
                await MainActor.run {
                    self.isLoading = false
                    completion(nil, error.localizedDescription)
                }
            }
        }
    }
    
    /// Get friend status for a specific user
    private func getFriendStatus(for userId: String) async -> EnhancedUserSearchResult.FriendStatus {
        guard let currentUserId = supabaseManager.currentUser?.id.description else {
            return .none
        }
        
        do {
            let response = try await supabaseManager.client.from("friends")
                .select("status, requester_id, addressee_id")
                .or("and(requester_id.eq.\(currentUserId.lowercased()),addressee_id.eq.\(userId.lowercased())),and(requester_id.eq.\(userId.lowercased()),addressee_id.eq.\(currentUserId.lowercased()))")
                .execute()
            
            if !response.data.isEmpty,
               let jsonArray = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
               let friendship = jsonArray.first,
               let status = friendship["status"] as? String,
               let requesterId = friendship["requester_id"] as? String {
                
                switch status {
                case "accepted":
                    return .accepted
                case "pending":
                    // Check if current user sent the request or received it
                    return requesterId.lowercased() == currentUserId.lowercased() ? .sent_request : .pending
                default:
                    return .none
                }
            }
            
            return .none
        } catch {
            print("❌ Error getting friend status: \(error)")
            return .none
        }
    }
    
    /// Get mutual friends count (real implementation)
    private func getMutualFriendsCount(for userId: String) async -> Int {
        guard let currentUserId = supabaseManager.currentUser?.id.description else {
            return 0
        }
        
        do {
            // Get my friends
            let myFriendsResponse = try await supabaseManager.client.from("friends")
                .select("requester_id, addressee_id")
                .or("requester_id.eq.\(currentUserId),addressee_id.eq.\(currentUserId)")
                .eq("status", value: "accepted")
                .execute()
            
            // Get their friends
            let theirFriendsResponse = try await supabaseManager.client.from("friends")
                .select("requester_id, addressee_id")
                .or("requester_id.eq.\(userId),addressee_id.eq.\(userId)")
                .eq("status", value: "accepted")
                .execute()
            
            if let myFriendsData = try? JSONSerialization.jsonObject(with: myFriendsResponse.data) as? [[String: Any]],
               let theirFriendsData = try? JSONSerialization.jsonObject(with: theirFriendsResponse.data) as? [[String: Any]] {
                
                // Extract my friend IDs
                var myFriendIds: Set<String> = []
                for friendship in myFriendsData {
                    if let requesterId = friendship["requester_id"] as? String,
                       let addresseeId = friendship["addressee_id"] as? String {
                        let friendId = requesterId.lowercased() == currentUserId.lowercased() ? addresseeId : requesterId
                        myFriendIds.insert(friendId.lowercased())
                    }
                }
                
                // Extract their friend IDs
                var theirFriendIds: Set<String> = []
                for friendship in theirFriendsData {
                    if let requesterId = friendship["requester_id"] as? String,
                       let addresseeId = friendship["addressee_id"] as? String {
                        let friendId = requesterId.lowercased() == userId.lowercased() ? addresseeId : requesterId
                        theirFriendIds.insert(friendId.lowercased())
                    }
                }
                
                // Find intersection (mutual friends)
                let mutualFriends = myFriendIds.intersection(theirFriendIds)
                return mutualFriends.count
            }
            
            return 0
        } catch {
            print("❌ Error calculating mutual friends: \(error)")
            return 0
        }
    }
    
    // MARK: - Content Discovery
    
    /// Fetch trending posts based on recent activity and engagement
    public func fetchTrendingPosts(limit: Int = 20, completion: @escaping ([TrendingPost]?, String?) -> Void) {
        print("🔥 Fetching trending posts...")
        isLoading = true
        
        Task {
            do {
                // Get recent posts with author information
                let response = try await self.supabaseManager.client.from("posts")
                    .select("""
                        id,
                        user_id,
                        vision_id,
                        image_url_back,
                        image_url_front,
                        caption,
                        created_at
                    """)
                    .gte("created_at", value: Calendar.current.date(byAdding: .day, value: -7, to: Date())!.ISO8601Format())
                    .order("created_at", ascending: false)
                    .limit(limit)
                    .execute()
                
                if response.status == 200 {
                    // Parse the response
                    if let rawString = String(data: response.data, encoding: .utf8) {
                        print("🔍 Trending posts raw data: \(rawString)")
                    }
                    
                    let decoder = JSONDecoder()
                    decoder.dateDecodingStrategy = .custom { decoder in
                        let container = try decoder.singleValueContainer()
                        let dateString = try container.decode(String.self)
                        
                        let formatters = [
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            ISO8601DateFormatter()
                        ]
                        
                        for formatter in formatters {
                            if let iso8601Formatter = formatter as? ISO8601DateFormatter {
                                if let date = iso8601Formatter.date(from: dateString) {
                                    return date
                                }
                            } else if let dateFormatter = formatter as? DateFormatter {
                                if let date = dateFormatter.date(from: dateString) {
                                    return date
                                }
                            }
                        }
                        
                        return Date()
                    }
                    
                    do {
                        let posts = try decoder.decode([SupabaseManager.PostModel].self, from: response.data)
                        
                        // Convert to trending posts (simplified for now)
                        let trendingPosts = posts.map { post in
                            TrendingPost(
                                id: post.id ?? UUID(),
                                user_id: post.user_id,
                                vision_id: post.vision_id,
                                image_url_back: post.image_url_back,
                                image_url_front: post.image_url_front,
                                caption: post.caption,
                                created_at: post.created_at ?? Date(),
                                engagement_score: Double.random(in: 0...100), // Simulated
                                author_username: nil, // Would be populated from join
                                author_display_name: nil,
                                author_profile_image: nil,
                                vision_identity: nil
                            )
                        }
                        
                        await MainActor.run {
                            self.isLoading = false
                            completion(trendingPosts, nil)
                        }
                        
                    } catch {
                        print("❌ Error decoding trending posts: \(error)")
                        await MainActor.run {
                            self.isLoading = false
                            completion([], nil)
                        }
                    }
                } else {
                    print("❌ Failed to fetch trending posts")
                    await MainActor.run {
                        self.isLoading = false
                        completion(nil, "Failed to fetch trending content")
                    }
                }
            } catch {
                print("❌ Error fetching trending posts: \(error.localizedDescription)")
                await MainActor.run {
                    self.isLoading = false
                    completion(nil, error.localizedDescription)
                }
            }
        }
    }
    
    /// Fetch trending visions based on recent activity
    public func fetchTrendingVisions(completion: @escaping ([TrendingVision]?, String?) -> Void) {
        print("🌟 Fetching trending visions...")
        
        Task {
            do {
                // This would require a more complex query in production
                // For now, fetch recent visions and simulate popularity
                let response = try await self.supabaseManager.client.from("visions")
                    .select("*")
                    .order("created_at", ascending: false)
                    .limit(20)
                    .execute()
                
                if response.status == 200 {
                    // Parse vision data and simulate trending metrics
                    let decoder = JSONDecoder()
                    decoder.dateDecodingStrategy = .custom { decoder in
                        let container = try decoder.singleValueContainer()
                        let dateString = try container.decode(String.self)
                        
                        let formatters = [
                            {
                                let formatter = DateFormatter()
                                formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
                                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                                return formatter
                            }(),
                            ISO8601DateFormatter()
                        ]
                        
                        for formatter in formatters {
                            if let iso8601Formatter = formatter as? ISO8601DateFormatter {
                                if let date = iso8601Formatter.date(from: dateString) {
                                    return date
                                }
                            } else if let dateFormatter = formatter as? DateFormatter {
                                if let date = dateFormatter.date(from: dateString) {
                                    return date
                                }
                            }
                        }
                        
                        return Date()
                    }
                    
                    do {
                        let visions = try decoder.decode([VisionModel].self, from: response.data)
                        
                        // Convert to trending visions with simulated metrics
                        let trendingVisions = visions.map { vision in
                            TrendingVision(
                                id: vision.id ?? UUID(),
                                identity: vision.identity,
                                description: "\(vision.action) for \(vision.days)", // Create description from action and days
                                posts_count: Int.random(in: 1...50),
                                recent_posts_count: Int.random(in: 0...10),
                                category: nil, // VisionModel doesn't have category field
                                created_at: vision.created_at ?? Date()
                            )
                        }.sorted { $0.recent_posts_count > $1.recent_posts_count }
                        
                        await MainActor.run {
                            completion(trendingVisions, nil)
                        }
                        
                    } catch {
                        print("❌ Error decoding trending visions: \(error)")
                        await MainActor.run {
                            completion([], nil)
                        }
                    }
                } else {
                    print("❌ Failed to fetch trending visions")
                    await MainActor.run {
                        completion(nil, "Failed to fetch trending visions")
                    }
                }
            } catch {
                print("❌ Error fetching trending visions: \(error.localizedDescription)")
                await MainActor.run {
                    completion(nil, error.localizedDescription)
                }
            }
        }
    }
    
    /// Get friend suggestions based on mutual connections and activity
    public func getFriendSuggestions(completion: @escaping ([EnhancedUserSearchResult]?, String?) -> Void) {
        print("💡 Getting friend suggestions...")
        
        Task {
            do {
                guard let currentUserId = self.supabaseManager.currentUser?.id.description else {
                    print("❌ User not authenticated")
                    await MainActor.run {
                        completion(nil, "User not authenticated")
                    }
                    return
                }
                
                // Step 1: Get all my current friends
                let myFriendsResponse = try await self.supabaseManager.client.from("friends")
                    .select("requester_id, addressee_id")
                    .or("requester_id.eq.\(currentUserId),addressee_id.eq.\(currentUserId)")
                    .eq("status", value: "accepted")
                    .execute()
                
                guard let myFriendsData = try? JSONSerialization.jsonObject(with: myFriendsResponse.data) as? [[String: Any]] else {
                    print("❌ Failed to get my friends data")
                    await MainActor.run {
                        completion([], nil)
                    }
                    return
                }
                
                // Extract my friend IDs
                var myFriendIds: Set<String> = []
                for friendship in myFriendsData {
                    if let requesterId = friendship["requester_id"] as? String,
                       let addresseeId = friendship["addressee_id"] as? String {
                        // Add the other person (not me) to my friends list
                        if requesterId.lowercased() == currentUserId.lowercased() {
                            myFriendIds.insert(addresseeId.lowercased())
                        } else {
                            myFriendIds.insert(requesterId.lowercased())
                        }
                    }
                }
                
                print("🔍 Found \(myFriendIds.count) friends for current user")
                
                // If no friends, show some random users instead
                if myFriendIds.isEmpty {
                    print("🔄 No friends found, showing random users...")
                    await self.getFallbackSuggestions(currentUserId: currentUserId, completion: completion)
                    return
                }
                
                // Step 2: For each of my friends, get their friends (friends-of-friends)
                var friendOfFriendCounts: [String: Int] = [:]
                
                for friendId in myFriendIds {
                    let friendsFriendsResponse = try await self.supabaseManager.client.from("friends")
                        .select("requester_id, addressee_id")
                        .or("requester_id.eq.\(friendId),addressee_id.eq.\(friendId)")
                        .eq("status", value: "accepted")
                        .execute()
                    
                    if let friendsFriendsData = try? JSONSerialization.jsonObject(with: friendsFriendsResponse.data) as? [[String: Any]] {
                        
                        for friendship in friendsFriendsData {
                            if let requesterId = friendship["requester_id"] as? String,
                               let addresseeId = friendship["addressee_id"] as? String {
                                
                                // Get the friend-of-friend (not my direct friend)
                                let friendOfFriendId = requesterId.lowercased() == friendId.lowercased() ? addresseeId.lowercased() : requesterId.lowercased()
                                
                                // Skip if it's me or already my direct friend
                                if friendOfFriendId != currentUserId.lowercased() && !myFriendIds.contains(friendOfFriendId) {
                                    friendOfFriendCounts[friendOfFriendId] = (friendOfFriendCounts[friendOfFriendId] ?? 0) + 1
                                }
                            }
                        }
                    }
                }
                
                print("🔍 Found \(friendOfFriendCounts.count) potential friend suggestions")
                
                // If no mutual friend suggestions, show fallback
                if friendOfFriendCounts.isEmpty {
                    print("🔄 No mutual friend suggestions, showing fallback users...")
                    await self.getFallbackSuggestions(currentUserId: currentUserId, completion: completion)
                    return
                }
                
                // Step 3: Get user details for the top suggestions
                let topSuggestionIds = Array(friendOfFriendCounts.sorted { $0.value > $1.value }.prefix(10).map { $0.key })
                
                // Get user profiles for suggestions
                let usersResponse = try await self.supabaseManager.client.from("user_profiles")
                    .select("id, username, displayName, profile_image_url")
                    .in("id", values: topSuggestionIds)
                    .execute()
                
                if usersResponse.status == 200 {
                    let decoder = JSONDecoder()
                    let users = try decoder.decode([SupabaseManager.UserSearchResult].self, from: usersResponse.data)
                    
                    // Convert to enhanced results with mutual friends count
                    let suggestions = users.map { user in
                        EnhancedUserSearchResult(
                            id: user.id,
                            username: user.username,
                            displayName: user.displayName,
                            profile_image_url: user.profile_image_url,
                            mutual_friends_count: friendOfFriendCounts[user.id.lowercased()],
                            last_active: nil,
                            friend_status: .none
                        )
                    }.sorted { ($0.mutual_friends_count ?? 0) > ($1.mutual_friends_count ?? 0) }
                    
                    print("✅ Returning \(suggestions.count) mutual friend suggestions")
                    await MainActor.run {
                        completion(Array(suggestions.prefix(5)), nil) // Return top 5 suggestions
                    }
                    
                } else {
                    print("❌ Failed to get user profiles for suggestions")
                    await self.getFallbackSuggestions(currentUserId: currentUserId, completion: completion)
                }
            } catch {
                print("❌ Error getting friend suggestions: \(error.localizedDescription)")
                await MainActor.run {
                    completion(nil, error.localizedDescription)
                }
            }
        }
    }
    
    /// Fallback suggestions when no mutual friends are available
    private func getFallbackSuggestions(currentUserId: String, completion: @escaping ([EnhancedUserSearchResult]?, String?) -> Void) async {
        do {
            // Get some random users who aren't already friends
            let response = try await supabaseManager.client.from("user_profiles")
                .select("id, username, displayName, profile_image_url")
                .neq("id", value: currentUserId)
                .limit(10)
                .execute()
            
            if response.status == 200 {
                let decoder = JSONDecoder()
                let users = try decoder.decode([SupabaseManager.UserSearchResult].self, from: response.data)
                
                // Filter out existing friends and pending requests
                var filteredUsers: [SupabaseManager.UserSearchResult] = []
                for user in users {
                    let friendStatus = await getFriendStatus(for: user.id)
                    if friendStatus == .none {
                        filteredUsers.append(user)
                    }
                }
                
                // Convert to enhanced results
                let suggestions = Array(filteredUsers.prefix(5)).map { user in
                    EnhancedUserSearchResult(
                        id: user.id,
                        username: user.username,
                        displayName: user.displayName,
                        profile_image_url: user.profile_image_url,
                        mutual_friends_count: 0, // No mutual friends in fallback
                        last_active: nil,
                        friend_status: .none
                    )
                }
                
                print("✅ Returning \(suggestions.count) fallback suggestions")
                await MainActor.run {
                    completion(suggestions, nil)
                }
            } else {
                print("❌ Failed to get fallback suggestions")
                await MainActor.run {
                    completion([], nil)
                }
            }
        } catch {
            print("❌ Error getting fallback suggestions: \(error.localizedDescription)")
            await MainActor.run {
                completion([], nil)
            }
        }
    }
    
    /// Get friend suggestions using efficient SQL query (alternative implementation)
    public func getFriendSuggestionsSQL(completion: @escaping ([EnhancedUserSearchResult]?, String?) -> Void) {
        print("💡 Getting friend suggestions via SQL...")
        
        Task {
            do {
                guard let currentUserId = self.supabaseManager.currentUser?.id.description else {
                    await MainActor.run {
                        completion(nil, "User not authenticated")
                    }
                    return
                }
                
                // Complex SQL query to find mutual friends
                let sqlQuery = """
                WITH my_friends AS (
                    SELECT CASE 
                        WHEN requester_id = '\(currentUserId)' THEN addressee_id 
                        ELSE requester_id 
                    END as friend_id
                    FROM friends 
                    WHERE (requester_id = '\(currentUserId)' OR addressee_id = '\(currentUserId)')
                    AND status = 'accepted'
                ),
                friends_of_friends AS (
                    SELECT CASE 
                        WHEN f.requester_id = mf.friend_id THEN f.addressee_id 
                        ELSE f.requester_id 
                    END as suggested_user_id,
                    COUNT(*) as mutual_count
                    FROM friends f
                    JOIN my_friends mf ON (f.requester_id = mf.friend_id OR f.addressee_id = mf.friend_id)
                    WHERE f.status = 'accepted'
                    AND CASE 
                        WHEN f.requester_id = mf.friend_id THEN f.addressee_id 
                        ELSE f.requester_id 
                    END != '\(currentUserId)'
                    AND CASE 
                        WHEN f.requester_id = mf.friend_id THEN f.addressee_id 
                        ELSE f.requester_id 
                    END NOT IN (SELECT friend_id FROM my_friends)
                    GROUP BY suggested_user_id
                )
                SELECT up.id, up.username, up.displayName, up.profile_image_url, fof.mutual_count
                FROM friends_of_friends fof
                JOIN user_profiles up ON up.id = fof.suggested_user_id
                ORDER BY fof.mutual_count DESC
                LIMIT 5
                """
                
                let response = try await self.supabaseManager.client.rpc("exec_sql", params: ["query": sqlQuery]).execute()
                
                if response.status == 200 {
                    // Parse the response manually since it's a custom query
                    if let jsonArray = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] {
                        
                        var suggestions: [EnhancedUserSearchResult] = []
                        
                        for row in jsonArray {
                            if let id = row["id"] as? String,
                               let username = row["username"] as? String,
                               let displayName = row["displayName"] as? String {
                                
                                let suggestion = EnhancedUserSearchResult(
                                    id: id,
                                    username: username,
                                    displayName: displayName,
                                    profile_image_url: row["profile_image_url"] as? String,
                                    mutual_friends_count: row["mutual_count"] as? Int,
                                    last_active: nil,
                                    friend_status: .none
                                )
                                
                                suggestions.append(suggestion)
                            }
                        }
                        
                        await MainActor.run {
                            completion(suggestions, nil)
                        }
                    } else {
                        await MainActor.run {
                            completion([], nil)
                        }
                    }
                } else {
                    print("❌ SQL query failed, falling back to Swift implementation")
                    // Fallback to the Swift implementation
                    self.getFriendSuggestions(completion: completion)
                }
            } catch {
                print("❌ Error with SQL friend suggestions: \(error.localizedDescription)")
                // Fallback to the Swift implementation
                self.getFriendSuggestions(completion: completion)
            }
        }
    }
}
