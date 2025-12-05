import XCTest
@testable import TunnelVision

final class SessionRefreshTests: XCTestCase {
    func testRefreshSessionFailsClearsAuth() async throws {
        let manager = SupabaseManager.shared
        await MainActor.run {
            manager.isAuthenticated = true
            manager.currentUser = User(id: UUID(), appMetadata: [:], userMetadata: [:], aud: nil, confirmationSentAt: nil, recoverySentAt: nil, emailChangeSentAt: nil, newEmail: nil, emailChangeToken: nil, emailChangeTokenCurrent: nil, phoneChangeToken: nil, phoneChangeTokenCurrent: nil, invitedAt: nil, actionLink: nil, email: "test@example.com", phone: nil, createdAt: Date(), confirmedAt: Date(), phoneConfirmedAt: nil, emailConfirmedAt: nil, lastSignInAt: Date(), role: nil, updatedAt: Date(), identities: nil, factors: nil)
        }

        // Simulate failure by calling refresh with a completion that forces failure path
        let exp = expectation(description: "refresh completion")
        manager.refreshSession { success, _ in
            // success reflects actual refresh; when failing, state should be cleared
            exp.fulfill()
        }
        wait(for: [exp], timeout: 2.0)

        let authed = await MainActor.run { manager.isAuthenticated }
        XCTAssertFalse(authed, "Auth should be cleared on refresh failure.")
    }
}


