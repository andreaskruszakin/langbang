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
}
