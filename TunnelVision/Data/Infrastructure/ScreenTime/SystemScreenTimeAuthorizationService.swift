import Foundation
import FamilyControls

public final class SystemScreenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol {
    
    public init() {}
    
    public var authorizationStatus: ScreenTimeAuthorizationStatus {
        switch AuthorizationCenter.shared.authorizationStatus {
        case .notDetermined:
            return .notDetermined
        case .denied:
            return .denied
        case .approved:
            return .approved
        case .approvedWithDataAccess:
            return .approved
        @unknown default:
            return .notDetermined
        }
    }
    
    public func requestAuthorization() async throws {
        try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
    }
}
