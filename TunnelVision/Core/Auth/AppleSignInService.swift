import Foundation
import AuthenticationServices
import UIKit

/// Specialized error for Apple Sign In failures
enum AppleSignInError: LocalizedError {
    case canceled
    case invalidCredential
    case invalidIdentityToken
    case custom(String)
    
    var errorDescription: String? {
        switch self {
        case .canceled: return "Sign in was canceled."
        case .invalidCredential: return "Invalid Apple ID credential."
        case .invalidIdentityToken: return "Unable to fetch identity token."
        case .custom(let msg): return msg
        }
    }
}

/// Results of a successful Apple Sign In
public struct AppleSignInResult: Sendable {
    public let idToken: String
    public let nonce: String
}

/// Protocol for Apple Sign In UI interactions.
@MainActor
public protocol AppleSignInProviding: AnyObject {
    func startSignIn() async throws -> AppleSignInResult
}

/// Handles the UI interaction with ASAuthorizationController (Apple ID Prompt).
/// Returns the ID Token and Nonce required for Supabase authentication.
@MainActor
final class AppleSignInService: NSObject, AppleSignInProviding {
    
    private var continuation: CheckedContinuation<AppleSignInResult, Error>?
    private var currentNonce: String?
    
    // MARK: - Public API
    
    func startSignIn() async throws -> AppleSignInResult {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            
            let nonce = CryptoUtils.randomNonceString()
            self.currentNonce = nonce
            
            let request = ASAuthorizationAppleIDProvider().createRequest()
            request.requestedScopes = [.fullName, .email]
            request.nonce = CryptoUtils.sha256(nonce)
            
            let controller = ASAuthorizationController(authorizationRequests: [request])
            controller.delegate = self
            controller.presentationContextProvider = self
            controller.performRequests()
        }
    }
}

extension AppleSignInService: ASAuthorizationControllerDelegate {
    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        guard let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let appleIDToken = appleIDCredential.identityToken,
              let idTokenString = String(data: appleIDToken, encoding: .utf8),
              let nonce = currentNonce else {
            continuation?.resume(throwing: AppleSignInError.invalidIdentityToken)
            continuation = nil
            return
        }
        
        continuation?.resume(returning: AppleSignInResult(idToken: idTokenString, nonce: nonce))
        continuation = nil
    }
    
    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        let mappedError: Error
        if let authError = error as? ASAuthorizationError, authError.code == .canceled {
            mappedError = AppleSignInError.canceled
        } else {
            mappedError = error
        }
        
        continuation?.resume(throwing: mappedError)
        continuation = nil
    }
}

extension AppleSignInService: ASAuthorizationControllerPresentationContextProviding {
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        return KeyWindowProvider.keyWindow() ?? UIWindow()
    }
}
