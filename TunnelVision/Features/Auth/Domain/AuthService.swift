import Foundation
import Supabase

struct AuthResult {
    let user: User
}

final class AuthService {
    private let client: SupabaseClient

    init(client: SupabaseClient) {
        self.client = client
    }

    func signOut() async throws {
        try await client.auth.signOut()
    }

    func resetPassword(email: String, redirectTo: URL? = nil) async throws {
        try await client.auth.resetPasswordForEmail(email, redirectTo: redirectTo)
    }

    func signIn(email: String, password: String) async throws -> AuthResult {
        let res = try await client.auth.signIn(email: email, password: password)
        return AuthResult(user: res.user)
    }

    func signUp(email: String, password: String) async throws -> AuthResult? {
        let res = try await client.auth.signUp(email: email, password: password)
        if let session = res.session { return AuthResult(user: session.user) }
        return AuthResult(user: res.user)
    }

    func signInWithApple(idToken: String, nonce: String) async throws -> User {
        let response = try await client.auth.signInWithIdToken(
            credentials: OpenIDConnectCredentials(
                provider: .apple,
                idToken: idToken,
                nonce: nonce
            )
        )
        return response.user
    }
}


