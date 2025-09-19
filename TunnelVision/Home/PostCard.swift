import SwiftUI
/// Deprecated: old Play-based feed card. Left for reference; not used.
struct FeedPostCard: View {
    let post: SupabaseManager.PostModel

    var body: some View {
        NativeFeedPostCard(post: post)
    }
}


