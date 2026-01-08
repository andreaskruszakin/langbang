import Foundation
import Realtime

/// Manages realtime subscriptions for post likes.
final class LikesRealtimeService {
    private let registry: RealtimeRegistry

    init(registry: RealtimeRegistry) {
        self.registry = registry
    }

    func makeSubscription(postId: UUID, source: String = "PostsService", onChange: @escaping () -> Void) async throws -> RealtimeSubscription {
        let pid = postId.uuidString.lowercased()
        let key = RealtimeChannelKey(schema: "public", table: "likes", filter: "post_id=eq.\(pid)")
        return try await registry.makeSubscription(key: key, source: source) { channel in
            channel.onPostgresChange(InsertAction.self, schema: "public", table: "likes", filter: "post_id=eq.\(pid)") { _ in onChange() }
            channel.onPostgresChange(DeleteAction.self, schema: "public", table: "likes", filter: "post_id=eq.\(pid)") { _ in onChange() }
        }
    }
}

