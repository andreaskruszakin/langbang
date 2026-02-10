import Foundation

struct MockConfig: AppConfigProtocol {
    var supabaseURL: URL = URL(string: "https://mock.supabase.co")!
    var supabaseAnonKey: String = "mock-key"
    var superwallAPIKey: String = "mock-superwall"
    var amplitudeAPIKey: String? = nil
    var amplitudeUseEUDataRegion: Bool = false
    var urlCacheMemoryCapacity: Int = 0
    var urlCacheDiskCapacity: Int = 0
    var enableSuperwallInDebug: Bool = false
    var resetPasswordRedirectURL: URL? = nil
}
