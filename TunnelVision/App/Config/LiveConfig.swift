import Foundation

struct LiveConfig: AppConfigProtocol {
    var supabaseURL: URL {
        let urlString = requiredString(forKey: "SUPABASE_URL")
        guard let url = URL(string: urlString) else {
            fatalError("Invalid SUPABASE_URL: \(urlString)")
        }
        return url
    }

    var supabaseAnonKey: String {
        requiredString(forKey: "SUPABASE_ANON_KEY")
    }

    var superwallAPIKey: String {
        "pk_ITn6UUmTbvzasIXi71hzx"
    }

    var amplitudeAPIKey: String? {
        string(forKey: "AMPLITUDE_API_KEY")
    }

    var amplitudeUseEUDataRegion: Bool {
        bool(forKey: "AMPLITUDE_USE_EU_REGION")
    }

    var urlCacheMemoryCapacity: Int {
        100 * 1024 * 1024 // 100 MB
    }

    var urlCacheDiskCapacity: Int {
        500 * 1024 * 1024 // 500 MB
    }

    var enableSuperwallInDebug: Bool {
        true
    }

    var resetPasswordRedirectURL: URL? {
        guard let str = string(forKey: "SUPABASE_RESET_REDIRECT") else { return nil }
        return URL(string: str)
    }

    private func requiredString(forKey key: String) -> String {
        if let value = string(forKey: key), !value.isEmpty { return value }
        fatalError("Missing required config '\(key)'. Provide it via Info.plist or environment.")
    }

    private func string(forKey key: String) -> String? {
        if let value = Bundle.main.object(forInfoDictionaryKey: key) as? String, !value.isEmpty { return value }
        if let value = ProcessInfo.processInfo.environment[key], !value.isEmpty { return value }
        return nil
    }

    private func bool(forKey key: String) -> Bool {
        guard let value = string(forKey: key)?.lowercased() else { return false }
        return value == "1" || value == "true" || value == "yes"
    }
}
