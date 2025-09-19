import Foundation
import Supabase

enum VisionManager {
    static func fetchUserVisions() async throws -> [VisionModel] {
        // Fetch visions for the current authenticated user
        let manager = SupabaseManager.shared
        guard let uid = manager.currentUser?.id else { return [] }
        let response = try await manager.client.from("visions")
            .select()
            .eq("user_id", value: uid.uuidString)
            .order("created_at", ascending: false)
            .execute()

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateString = try container.decode(String.self)
            // Try common Supabase formats
            let formatters: [Any] = [
                {
                    let f = DateFormatter()
                    f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSXXXXX"
                    f.locale = Locale(identifier: "en_US_POSIX")
                    f.timeZone = TimeZone(secondsFromGMT: 0)
                    return f
                }(),
                ISO8601DateFormatter(),
                {
                    let f = DateFormatter()
                    f.dateFormat = "yyyy-MM-dd'T'HH:mm:ssXXXXX"
                    f.locale = Locale(identifier: "en_US_POSIX")
                    f.timeZone = TimeZone(secondsFromGMT: 0)
                    return f
                }()
            ]
            for fm in formatters {
                if let iso = fm as? ISO8601DateFormatter, let d = iso.date(from: dateString) { return d }
                if let df = fm as? DateFormatter, let d = df.date(from: dateString) { return d }
            }
            return Date()
        }
        return try decoder.decode([VisionModel].self, from: response.data)
    }

    static func createVision(client: SupabaseClient, model: VisionModel) async throws -> VisionModel {
        let toInsert = model
        let response = try await client.from("visions")
            .insert(toInsert)
            .select()
            .single()
            .execute()

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let s = try container.decode(String.self)
            let iso = ISO8601DateFormatter()
            return iso.date(from: s) ?? Date()
        }
        return try decoder.decode(VisionModel.self, from: response.data)
    }
}
