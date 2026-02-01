import Foundation

enum SupabaseConfig {
    private static func requiredString(forKey key: String) -> String {
        if let value = string(forKey: key), !value.isEmpty { return value }
        fatalError("Missing required Supabase config '\(key)'. Provide it via Info.plist or environment.")
    }

    private static func string(forKey key: String) -> String? {
        if let value = Bundle.main.object(forInfoDictionaryKey: key) as? String, !value.isEmpty { return value }
        if let value = ProcessInfo.processInfo.environment[key], !value.isEmpty { return value }
        return nil
    }

    static var url: URL {
        let urlString = requiredString(forKey: "SUPABASE_URL")
        guard let url = URL(string: urlString) else {
            fatalError("Invalid SUPABASE_URL: \(urlString)")
        }
        return url
    }

    static var anonKey: String {
        requiredString(forKey: "SUPABASE_ANON_KEY")
    }

    /// Optional redirect URL for password reset links (deep link into the app).
    static var resetPasswordRedirectURL: URL? {
        guard let str = string(forKey: "SUPABASE_RESET_REDIRECT") else { return nil }
        return URL(string: str)
    }
}
