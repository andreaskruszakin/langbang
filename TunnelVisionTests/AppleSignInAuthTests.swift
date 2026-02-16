import XCTest
import Auth
@testable import TunnelVision

final class AppleSignInAuthTests: XCTestCase {
    func testNonceForwardedWhenTokenContainsNonceClaim() throws {
        let token = try makeJWT(payload: ["sub": "user-1", "nonce": "hashed-value"])
        let nonce = AppleIDTokenClaims.nonceForVerification(rawNonce: "raw-nonce", idToken: token)
        XCTAssertEqual(nonce, "raw-nonce")
    }

    func testNonceOmittedWhenTokenHasNoNonceClaim() throws {
        let token = try makeJWT(payload: ["sub": "user-1", "email": "test@example.com"])
        let nonce = AppleIDTokenClaims.nonceForVerification(rawNonce: "raw-nonce", idToken: token)
        XCTAssertNil(nonce)
    }

    func testNonceFallsBackWhenTokenParsingFails() {
        let nonce = AppleIDTokenClaims.nonceForVerification(rawNonce: "raw-nonce", idToken: "not-a-jwt")
        XCTAssertEqual(nonce, "raw-nonce")
    }

    func testErrorMapperHandlesDisabledAppleProvider() {
        let error = StubError("AuthApiError(message: provider is not enabled)")
        let mapped = error.asDomainError
        XCTAssertEqual(
            mapped,
            .backend("Sign in with Apple is not enabled right now. Please try again later.")
        )
    }

    func testErrorMapperHandlesNonceValidationFailure() {
        let error = StubError("AuthApiError(message: nonce mismatch)")
        let mapped = error.asDomainError
        XCTAssertEqual(
            mapped,
            .backend("Sign in with Apple couldn't be verified. Please try again.")
        )
    }

    func testErrorMapperKeepsInvalidPayloadForDecodingFailures() {
        let error = StubError("DecodingError: json data corrupted")
        XCTAssertEqual(error.asDomainError, .invalidPayload)
    }

    func testErrorMapperHandlesUnexpectedFailureFromAuthAPI() {
        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 500,
            httpVersion: nil,
            headerFields: nil
        )!
        let error = AuthError.api(
            message: "Database error saving new user",
            errorCode: .unexpectedFailure,
            underlyingData: Data(),
            underlyingResponse: response
        )

        XCTAssertEqual(
            error.asDomainError,
            .backend("Sign in is temporarily unavailable. Please try again.")
        )
    }

    func testErrorMapperHandlesTypedNonceValidationFailure() {
        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 400,
            httpVersion: nil,
            headerFields: nil
        )!
        let error = AuthError.api(
            message: "Validation failed: nonce mismatch",
            errorCode: .validationFailed,
            underlyingData: Data(),
            underlyingResponse: response
        )

        XCTAssertEqual(
            error.asDomainError,
            .backend("Sign in with Apple couldn't be verified. Please try again.")
        )
    }

    private func makeJWT(payload: [String: Any]) throws -> String {
        let headerData = try JSONSerialization.data(withJSONObject: ["alg": "none", "typ": "JWT"])
        let payloadData = try JSONSerialization.data(withJSONObject: payload)

        return [
            headerData.base64URLEncodedString(),
            payloadData.base64URLEncodedString(),
            ""
        ].joined(separator: ".")
    }
}

private struct StubError: Error, CustomStringConvertible {
    let description: String

    init(_ description: String) {
        self.description = description
    }
}

private extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
