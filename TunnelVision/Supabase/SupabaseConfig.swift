import Foundation

enum SupabaseConfig {
    private static func string(forKey key: String) -> String? {
        if let value = Bundle.main.object(forInfoDictionaryKey: key) as? String, !value.isEmpty { return value }
        if let value = ProcessInfo.processInfo.environment[key], !value.isEmpty { return value }
        return nil
    }

    // Provide safe fallbacks for dev so the app doesn't crash if keys are absent.
    private static let fallbackURLString = "https://yblncmeaawxbltadiaio.supabase.co"
    private static let fallbackAnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InlibG5jbWVhYXd4Ymx0YWRpYWlvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDY4MDYyNDUsImV4cCI6MjA2MjM4MjI0NX0.Ne4qPhf0JWfRW6M_U3hT1nK7XRBXSoCYIjTQ6JcdCOg"

    static var url: URL {
        let urlString = string(forKey: "SUPABASE_URL") ?? fallbackURLString
        return URL(string: urlString) ?? URL(string: fallbackURLString)!
    }

    static var anonKey: String {
        string(forKey: "SUPABASE_ANON_KEY") ?? fallbackAnonKey
    }
}


