import SwiftUI

struct PostCard: View {
    // User info
    let username: String
    let profileImage: UIImage?
    let timestamp: String
    
    // Content
    let visionTitle: String
    let mainPhoto: UIImage
    let selfiePhoto: UIImage
    
    var body: some View {
        VStack(spacing: 0) {
            // Header with user info and vision title
            HStack(spacing: 8) {
                // Profile image
                if let profileImage = profileImage {
                    Image(uiImage: profileImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 36, height: 36)
                        .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 36, height: 36)
                        .overlay(
                            Image(systemName: "person.fill")
                                .foregroundColor(.gray)
                                .font(.system(size: 18))
                        )
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    // Username and timestamp
                    HStack {
                        Text(username)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.white)
                        
                        Text(timestamp)
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                    
                    // Vision title
                    Text(visionTitle.uppercased())
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
                
                Spacer()
                
                // Options button
                Button(action: {
                    // Options action
                }) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 20))
                        .foregroundColor(.white)
                        .rotationEffect(Angle(degrees: 90))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.black)
            
            // Main content
            ZStack(alignment: .topLeading) {
                // Main photo
                Image(uiImage: mainPhoto)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .cornerRadius(12, corners: [.bottomLeft, .bottomRight])
                    .padding(.horizontal, 1) // Thin padding for rounded corners
                
                // Selfie overlay
                Image(uiImage: selfiePhoto)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 90, height: 90)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.black, lineWidth: 1)
                    )
                    .padding(16)
                
                // Bottom action buttons overlay
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        VStack(spacing: 12) {
                            // Comment button
                            Button(action: {
                                // Comment action
                            }) {
                                ZStack {
                                    Circle()
                                        .fill(Color.black.opacity(0.5))
                                        .frame(width: 40, height: 40)
                                    
                                    Image(systemName: "message")
                                        .font(.system(size: 20))
                                        .foregroundColor(.white)
                                }
                            }
                            
                            // Fire/reaction button
                            Button(action: {
                                // Reaction action
                            }) {
                                ZStack {
                                    Circle()
                                        .fill(Color.black.opacity(0.5))
                                        .frame(width: 40, height: 40)
                                    
                                    Image(systemName: "flame")
                                        .font(.system(size: 20))
                                        .foregroundColor(.white)
                                }
                            }
                        }
                        .padding(16)
                    }
                }
            }
        }
        .background(Color.black)
        .cornerRadius(12)
    }
}

// Helper extension for rounded specific corners
extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners
    
    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        
        PostCard(
            username: "pukhadavd",
            profileImage: UIImage(systemName: "person.crop.circle.fill"),
            timestamp: "now",
            visionTitle: "shoot content",
            mainPhoto: UIImage(systemName: "photo")!,
            selfiePhoto: UIImage(systemName: "person.crop.square")!
        )
        .padding()
    }
} 