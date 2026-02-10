import Foundation

struct StagingConfig: AppConfigProtocol {
    var supabaseURL: URL {
        let urlString = string(forKey: "STAGING_SUPABASE_URL") ?? "https://staging.supabase.co"
        return URL(string: urlString)!
    }

    var supabaseAnonKey: String {
        string(forKey: "STAGING_SUPABASE_ANON_KEY") ?? "staging-key"
    }

    var superwallAPIKey: String {
        "pk_staging_key"
    }

    var amplitudeAPIKey: String? {
        string(forKey: "STAGING_AMPLITUDE_API_KEY") ?? string(forKey: "AMPLITUDE_API_KEY")
    }

    var amplitudeUseEUDataRegion: Bool {
        bool(forKey: "STAGING_AMPLITUDE_USE_EU_REGION") || bool(forKey: "AMPLITUDE_USE_EU_REGION")
    }

    var urlCacheMemoryCapacity: Int {
        100 * 1024 * 1024
    }

    var urlCacheDiskCapacity: Int {
        500 * 1024 * 1024
    }

    var enableSuperwallInDebug: Bool {
        true
    }

    var resetPasswordRedirectURL: URL? {
        guard let str = string(forKey: "STAGING_SUPABASE_RESET_REDIRECT") else { return nil }
        return URL(string: str)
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
