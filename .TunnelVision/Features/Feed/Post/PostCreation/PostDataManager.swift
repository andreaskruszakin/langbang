import SwiftUI
import Combine
import Observation

// Data structure for post information
struct PostData: Identifiable {
    let id = UUID()
    let username: String
    let timestamp: String
    let visionTitle: String
    let mainPhoto: UIImage
    let selfiePhoto: UIImage?
    let profileImage: UIImage?
    let dateCreated: Date
    
    init(username: String, 
         timestamp: String = "now", 
         visionTitle: String, 
         mainPhoto: UIImage, 
         selfiePhoto: UIImage?, 
         profileImage: UIImage? = nil,
         dateCreated: Date = Date()) {
        self.username = username
        self.timestamp = timestamp
        self.visionTitle = visionTitle
        self.mainPhoto = mainPhoto
        self.selfiePhoto = selfiePhoto
        self.profileImage = profileImage
        self.dateCreated = dateCreated
    }
}

@Observable
class PostDataManager {
    var posts: [PostData] = []
    
    // Singleton instance for app-wide access
    static let shared = PostDataManager()
    
    private init() {
        // Load posts from storage if available
        loadSamplePosts()
    }
    
    // Add a new post
    func addPost(username: String, visionTitle: String, mainPhoto: UIImage, selfiePhoto: UIImage?, profileImage: UIImage? = nil) {
        let newPost = PostData(
            username: username,
            visionTitle: visionTitle,
            mainPhoto: mainPhoto,
            selfiePhoto: selfiePhoto,
            profileImage: profileImage
        )
        
        // Add to the beginning of the array so newest posts appear first
        posts.insert(newPost, at: 0)
        
        // In a real app, you would save to persistent storage here
    }
    
    // Load sample posts for demonstration
    private func loadSamplePosts() {
        // Only add sample posts if we don't have any
        if posts.isEmpty {
            // Add sample post with system images
            posts.append(PostData(
                username: "pukhadavd",
                timestamp: "now",
                visionTitle: "shoot content",
                mainPhoto: UIImage(systemName: "photo.fill")!,
                selfiePhoto: UIImage(systemName: "person.crop.square.fill"),
                profileImage: UIImage(systemName: "person.circle.fill")!
            ))
        }
    }
} 