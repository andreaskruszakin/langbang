import Foundation

public protocol AuthSignOutProviding {
    func signOut(completion: @escaping (Bool, String?) -> Void)
}
