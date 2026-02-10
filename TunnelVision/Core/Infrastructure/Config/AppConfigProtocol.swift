import Foundation

protocol AppConfigProtocol {
    var supabaseURL: URL { get }
    var supabaseAnonKey: String { get }
    var superwallAPIKey: String { get }
    var amplitudeAPIKey: String? { get }
    var amplitudeUseEUDataRegion: Bool { get }
    
    var urlCacheMemoryCapacity: Int { get }
    var urlCacheDiskCapacity: Int { get }
    
    var enableSuperwallInDebug: Bool { get }
    var resetPasswordRedirectURL: URL? { get }
}
