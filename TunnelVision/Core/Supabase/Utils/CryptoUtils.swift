import Foundation
import CryptoKit

/// Cryptographic utilities for authentication flows.
enum CryptoUtils {
    
    /// Generates a cryptographically secure random nonce string.
    /// Used for Apple Sign In to prevent replay attacks.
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
    /// Returns lowercase hex string representation.
    static func sha256(_ input: String) -> String {
        let data = Data(input.utf8)
        let hashed = SHA256.hash(data: data)
        return hashed.compactMap { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - SupabaseManager Compatibility

extension SupabaseManager {
    /// Generates a random nonce string for authentication.
    nonisolated static func randomNonceString(length: Int = 32) -> String {
        CryptoUtils.randomNonceString(length: length)
    }
    
    /// Computes SHA256 hash of the input string.
    nonisolated static func sha256(_ input: String) -> String {
        CryptoUtils.sha256(input)
    }
}
