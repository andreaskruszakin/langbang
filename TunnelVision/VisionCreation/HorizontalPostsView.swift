import SwiftUI

struct HorizontalPostsView: View {
    let posts: [SupabaseManager.PostModel]
    
    @State private var dragOffset: CGFloat = 0
    @State private var currentOffset: CGFloat = 0
    
    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 16) {
                ForEach(posts, id: \.id) { post in
                    VisionProgressCard(post: post)
                }
            }
            .padding(.horizontal, 16)
            .offset(x: currentOffset + dragOffset)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        // Only respond to horizontal movement
                        if abs(value.translation.width) > abs(value.translation.height) {
                            dragOffset = value.translation.width
                        }
                    }
                    .onEnded { value in
                        // Only respond to horizontal movement
                        if abs(value.translation.width) > abs(value.translation.height) {
                            let cardWidth: CGFloat = 180 + 16 // card width + spacing
                            let totalWidth = CGFloat(posts.count) * cardWidth
                            let maxOffset = max(0, totalWidth - geometry.size.width + 32) // 32 for padding
                            
                            currentOffset = max(-maxOffset, min(0, currentOffset + dragOffset))
                        }
                        dragOffset = 0
                    }
            )
            .animation(.easeOut(duration: 0.3), value: currentOffset)
        }
        .frame(height: 240)
        .clipped()
    }
}

#Preview {
    HorizontalPostsView(posts: [])
        .background(Color.black)
} 