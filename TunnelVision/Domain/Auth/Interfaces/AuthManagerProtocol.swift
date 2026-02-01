import Foundation

public protocol AuthManagerProtocol: AnyObject {
    func bootstrapSession()
    func refreshSession() async throws
    func sendPasswordReset(email: String) async throws
    func signInWithApple() async throws
    func signUp(email: String, password: String) async throws
    func signIn(email: String, password: String) async throws
    func signOut() async throws
    func updatePassword(_ newPassword: String) async throws
    
    @discardableResult
    func handleAuthURL(_ url: URL) async -> Bool
}
