import Foundation
import UIKit
import CryptoKit

// MARK: - CryptoUtils

/// Cryptographic utilities for authentication flows.
enum CryptoUtils {
    /// Generates a cryptographically secure random nonce string.
    static func randomNonceString(length: Int = 32) -> String {
        precondition(length > 0)
        let charset: [Character] = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var result = ""
        var remainingLength = length
        
        while remainingLength > 0 {
            var randoms = [UInt8](repeating: 0, count: 16)
            let errorCode = SecRandomCopyBytes(kSecRandomDefault, randoms.count, &randoms)
            if errorCode != errSecSuccess {
                fatalError("Unable to generate nonce. SecRandomCopyBytes failed with OSStatus \(errorCode)")
            }
            randoms.forEach { random in
                if remainingLength == 0 { return }
                if random < charset.count {
                    result.append(charset[Int(random)])
                    remainingLength -= 1
                }
            }
        }
        return result
    }
    
    /// Computes SHA256 hash of the input string.
    static func sha256(_ input: String) -> String {
        let data = Data(input.utf8)
        let hashed = SHA256.hash(data: data)
        return hashed.compactMap { String(format: "%02x", $0) }.joined()
    }
    
    /// Computes SHA1 hash of the input data.
    static func sha1(_ data: Data) -> String {
        let hashed = Insecure.SHA1.hash(data: data)
        return hashed.compactMap { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - DBCallCounter

/// Debug-only counter for repository query execution per operation.
enum DBCallCounter {
#if DEBUG
    final class Counter {
        var count: Int = 0
    }

    @TaskLocal private static var current: Counter?

    static func withCount<T>(label: String, operation: () async throws -> T) async rethrows -> (T, Int) {
        let counter = Counter()
        return try await $current.withValue(counter) {
            let result = try await operation()
            return (result, counter.count)
        }
    }

    static func increment() {
        current?.count += 1
    }
#else
    static func withCount<T>(label: String, operation: () async throws -> T) async rethrows -> (T, Int) {
        (try await operation(), 0)
    }

    static func increment() {}
#endif
}

// MARK: - AnyCodable

/// A type-safe wrapper for Any values that can be encoded and decoded.
public struct AnyCodable: Codable, Equatable {
    public let value: Any
    
    public init(_ value: Any) {
        self.value = value
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let obj = try? container.decode([String: AnyCodable].self) {
            self.value = obj.mapValues { $0.value }
            return
        }
        if let arr = try? container.decode([AnyCodable].self) {
            self.value = arr.map { $0.value }
            return
        }
        if let s = try? container.decode(String.self) {
            self.value = s
            return
        }
        if let i = try? container.decode(Int.self) {
            self.value = i
            return
        }
        if let d = try? container.decode(Double.self) {
            self.value = d
            return
        }
        if let b = try? container.decode(Bool.self) {
            self.value = b
            return
        }
        self.value = NSNull()
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case let v as [String: Any]:
            try container.encode(v.mapValues { AnyCodable($0) })
        case let v as [Any]:
            try container.encode(v.map { AnyCodable($0) })
        case let v as String:
            try container.encode(v)
        case let v as Int:
            try container.encode(v)
        case let v as Double:
            try container.encode(v)
        case let v as Bool:
            try container.encode(v)
        default:
            try container.encodeNil()
        }
    }

    public static func == (lhs: AnyCodable, rhs: AnyCodable) -> Bool {
        switch (lhs.value, rhs.value) {
        case let (l as String, r as String): return l == r
        case let (l as Int, r as Int): return l == r
        case let (l as Double, r as Double): return l == r
        case let (l as Bool, r as Bool): return l == r
        case (is NSNull, is NSNull): return true
        case let (l as [String: Any], r as [String: Any]):
            return NSDictionary(dictionary: l).isEqual(to: r)
        case let (l as [Any], r as [Any]):
            return NSArray(array: l).isEqual(to: r)
        default: return false
        }
    }
}

// MARK: - SyncTracker

/// Thread-safe coordinator that prevents redundant network syncs.
public final actor SyncTracker {
    public static let shared = SyncTracker()
    
    private var inFlightRequests: Set<String> = []
    private var lastSyncTimes: [String: Date] = [:]
    private let defaultTTL: TimeInterval = 60
    
    private init() {}
    
    public func startSync(key: String, force: Bool = false) -> Bool {
        if inFlightRequests.contains(key) { return false }
        if !force, let lastSync = lastSyncTimes[key], Date().timeIntervalSince(lastSync) < defaultTTL {
            return false
        }
        inFlightRequests.insert(key)
        return true
    }
    
    public func endSync(key: String, success: Bool = true) {
        inFlightRequests.remove(key)
        if success { lastSyncTimes[key] = Date() }
    }
    
    public func reset() {
        inFlightRequests.removeAll()
        lastSyncTimes.removeAll()
    }
}

// MARK: - AppShareHelper

/// Helper for sharing TunnelVision app with friends
enum AppShareHelper {
    
    // MARK: - App Store / TestFlight URLs
    
    /// App Store URL (use when app is live on App Store)
    static let appStoreURL = "https://apps.apple.com/app/tunnelvision/id6504266638"
    
    /// TestFlight URL (use during beta testing)
    static let testFlightURL = "https://testflight.apple.com/join/KUgfJ753"
    
    /// Current share URL - change this when transitioning from TestFlight to App Store
    static var shareURL: String {
        // TODO: Change to appStoreURL when app is live on App Store
        #if DEBUG
        return testFlightURL
        #else
        return appStoreURL
        #endif
    }
    
    // MARK: - Share Messages
    
    /// Default share message for inviting friends
    static let defaultShareMessage = """
    Hey, consider this your "get your life together" invite. I'm using TunnelVision to build better habits and stay focused — let's do this together. Try it free for 7 days and we can keep each other accountable.
    """
    
    /// Share message with profile username
    static func shareMessageWithProfile(username: String) -> String {
        """
        Hey, consider this your "get your life together" invite. I'm using TunnelVision to build better habits and stay focused — let's do this together. Try it free for 7 days and we can keep each other accountable.
        
        Add me: @\(username)
        """
    }
    
    // MARK: - Share Actions
    
    /// Share the app with the default message
    @MainActor
    static func shareApp(from viewController: UIViewController? = nil) {
        // Combine message and URL into single string so all apps receive both
        let shareText = """
        \(defaultShareMessage)
        
        \(shareURL)
        """
        
        presentShareSheet(items: [shareText], from: viewController)
    }
    
    /// Share the app with profile username included
    @MainActor
    static func shareProfile(username: String, from viewController: UIViewController? = nil) {
        // Combine message and URL into single string so all apps receive both
        let shareText = """
        \(shareMessageWithProfile(username: username))
        
        \(shareURL)
        """
        
        presentShareSheet(items: [shareText], from: viewController)
    }
    
    // MARK: - Private
    
    @MainActor
    private static func presentShareSheet(items: [Any], from viewController: UIViewController?) {
        let activityVC = UIActivityViewController(activityItems: items, applicationActivities: nil)
        
        // Exclude some activity types that don't make sense
        activityVC.excludedActivityTypes = [
            .assignToContact,
            .addToReadingList,
            .openInIBooks,
            .markupAsPDF
        ]
        
        // Find the topmost presented view controller
        guard let presenter = viewController ?? findTopmostViewController() else {
            return
        }
        
        // Handle iPad popover presentation
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        
        presenter.present(activityVC, animated: true)
    }
    
    /// Finds the topmost presented view controller to present from
    @MainActor
    private static func findTopmostViewController() -> UIViewController? {
        guard let rootVC = KeyWindowProvider.keyWindow()?.rootViewController else {
            return nil
        }
        
        var topVC = rootVC
        while let presented = topVC.presentedViewController {
            topVC = presented
        }
        
        return topVC
    }
}
