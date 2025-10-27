import SwiftUI

struct PostsGrid: View {
    let posts: [ProfileViewModel.PostItem]
    var onTapPost: (UUID) -> Void = { _ in }

    private let columns = [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(posts) { item in
                ProfilePostCard(item: item) { onTapPost(item.id) }
            }
        }
        .padding(.bottom, 20)
    }
}

#Preview {
    let sample = (0..<6).map { _ in ProfileViewModel.PostItem(id: UUID(), backURL: "https://picsum.photos/900/1200", frontURL: "https://picsum.photos/200/300", isPinned: Bool.random(), likeCount: 0, createdAt: Date()) }
    return ZStack { Color.black.ignoresSafeArea(); PostsGrid(posts: sample) }
        .preferredColorScheme(.dark)
}


