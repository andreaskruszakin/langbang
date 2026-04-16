import Foundation

/// Parsed approval payload from the APNs `userInfo` dictionary.
/// Expected JSON shape (alongside the standard `aps` dictionary):
/// ```
/// "approval": {
///   "request_id":       "<uuid>",
///   "app_token":        "<base64>" | null,
///   "category_token":   "<base64>" | null,
///   "duration_minutes": 10
/// }
/// ```
struct ApprovalPayload {
    let requestId: UUID
    let appToken: String?
    let categoryToken: String?
    let durationMinutes: Int

    init?(userInfo: [AnyHashable: Any]) {
        guard let approval = userInfo["approval"] as? [String: Any] else { return nil }
        guard let requestIdString = approval["request_id"] as? String,
              let requestId = UUID(uuidString: requestIdString) else { return nil }
        guard let durationMinutes = approval["duration_minutes"] as? Int, durationMinutes > 0 else { return nil }

        let appToken = (approval["app_token"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let categoryToken = (approval["category_token"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        guard appToken != nil || categoryToken != nil else { return nil }

        self.requestId = requestId
        self.appToken = appToken
        self.categoryToken = categoryToken
        self.durationMinutes = durationMinutes
    }
}
