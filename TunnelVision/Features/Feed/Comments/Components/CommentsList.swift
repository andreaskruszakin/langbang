import SwiftUI

struct CommentsList: View {
    let comments: [SupabaseManager.CommentModel]
    let currentUserId: UUID?
    var onLoadMore: () -> Void = {}
    var onDelete: (UUID) -> Void = { _ in }
    var onProfileTap: (UUID) -> Void = { _ in }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            ForEach(Array(comments.enumerated()), id: \.element.id) { idx, cm in
                CommentCell(
                    model: cm,
                    isMine: { if let uid = currentUserId { return cm.user_id == uid } else { return false } }(),
                    onDelete: { onDelete($0) },
                    onProfileTap: onProfileTap
                )
                    .onAppear {
                        if idx == comments.count - 1 { onLoadMore() }
                    }
            }
        }
    }
}

#Preview("Comments List – samples") {
    var c1 = SupabaseManager.CommentModel(id: UUID(), post_id: UUID(), user_id: UUID(), comment_text: "Nice shot!", created_at: Date().addingTimeInterval(-60*5))
    c1.username = "ava"
    c1.profileImageUrl = "https://picsum.photos/seed/ava/200"
    var c2 = SupabaseManager.CommentModel(id: UUID(), post_id: UUID(), user_id: UUID(), comment_text: "Love the light here ✨", created_at: Date().addingTimeInterval(-60*60))
    c2.username = "ben"
    c2.profileImageUrl = "https://picsum.photos/seed/ben/200"
    var c3 = SupabaseManager.CommentModel(id: UUID(), post_id: UUID(), user_id: UUID(), comment_text: "Reply and thread coming soon…", created_at: Date().addingTimeInterval(-60*60*26))
    c3.username = "cara"
    c3.profileImageUrl = "https://picsum.photos/seed/cara/200"
    let arr = [c1,c2,c3]
    return ZStack { Color.black.ignoresSafeArea()
        ScrollView {
            CommentsList(comments: arr, currentUserId: nil, onProfileTap: { _ in })
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}


