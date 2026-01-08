import SwiftUI

struct PostsGrid: View {
    let posts: [ProfileViewModel.PostItem]
    var isOwner: Bool = true
    var onTapPost: (ProfileViewModel.PostItem) -> Void = { _ in }
    var onDeletePost: ((ProfileViewModel.PostItem) -> Void)?

    private let columns = [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(posts) { item in
                ProfilePostCard(item: item) { onTapPost(item) }
                    .if(isOwner) { view in
                        view.contextMenu {
                            Button(role: .destructive) {
                                onDeletePost?(item)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
            }
        }
        .padding(.bottom, 20)
    }
}

// MARK: - Conditional View Modifier
private extension View {
    @ViewBuilder
    func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}

#Preview {
    let sample: [ProfileViewModel.PostItem] = (0..<6).map { _ in
        ProfileViewModel.PostItem(
            id: UUID(),
            backURL: "https://picsum.photos/900/1200",
            frontURL: "https://picsum.photos/200/300",
            likeCount: 0,
            createdAt: Date(),
            captureId: UUID(),
            visionId: UUID()
        )
    }
    ZStack { Color.black.ignoresSafeArea(); PostsGrid(posts: sample) }
        .preferredColorScheme(.dark)
}


