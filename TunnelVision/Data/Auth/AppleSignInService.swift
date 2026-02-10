import Foundation
import AuthenticationServices
import UIKit

public struct AppleUserName: Sendable {
    public let givenName: String?
    public let familyName: String?
}

/// Results of a successful Apple Sign In
public struct AppleSignInResult: Sendable {
    public let idToken: String
    public let nonce: String?
    public let authorizationCode: String?
    public let userName: AppleUserName?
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
    private var presentationAnchor: ASPresentationAnchor?
    
    // MARK: - Public API
    
    func startSignIn() async throws -> AppleSignInResult {
        guard continuation == nil else {
            throw DomainError.conflict
        }
        guard let anchor = KeyWindowProvider.keyWindow() else {
            throw DomainError.backend("Unable to present Sign in with Apple. Please try again.")
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            self.presentationAnchor = anchor
            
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
        guard let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential else {
            finish(with: .failure(DomainError.invalidPayload))
            return
        }

        guard let appleIDToken = appleIDCredential.identityToken,
              let idTokenString = String(data: appleIDToken, encoding: .utf8),
              !idTokenString.isEmpty else {
            finish(
                with: .failure(
                    DomainError.backend("Sign in with Apple didn't return a valid identity token.")
                )
            )
            return
        }

        let authorizationCode = appleIDCredential.authorizationCode
            .flatMap { String(data: $0, encoding: .utf8) }
        let userName = AppleUserName(
            givenName: appleIDCredential.fullName?.givenName,
            familyName: appleIDCredential.fullName?.familyName
        )

        finish(
            with: .success(
                AppleSignInResult(
                    idToken: idTokenString,
                    nonce: currentNonce,
                    authorizationCode: authorizationCode,
                    userName: userName
                )
            )
        )
    }
    
    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        let mappedError: Error
        if let authError = error as? ASAuthorizationError, authError.code == .canceled {
            mappedError = DomainError.canceled
        } else {
            mappedError = error
        }

        finish(with: .failure(mappedError))
    }

    private func finish(with result: Result<AppleSignInResult, Error>) {
        switch result {
        case .success(let payload):
            continuation?.resume(returning: payload)
        case .failure(let error):
            continuation?.resume(throwing: error)
        }
        continuation = nil
        currentNonce = nil
        presentationAnchor = nil
    }
}

extension AppleSignInService: ASAuthorizationControllerPresentationContextProviding {
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        presentationAnchor ?? KeyWindowProvider.keyWindow() ?? UIWindow()
    }
}
