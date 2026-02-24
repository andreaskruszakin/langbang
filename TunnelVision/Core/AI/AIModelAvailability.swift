import Foundation
#if canImport(FoundationModels) && !targetEnvironment(simulator)
import FoundationModels
#endif

public enum AIModelAvailability: Equatable {
    case available
    case notEnabled
    case modelNotReady
    case notSupported
}

public protocol AIModelAvailabilityProviding {
    func currentAvailability() -> AIModelAvailability
}

public struct SystemAIModelAvailabilityProvider: AIModelAvailabilityProviding {
    public init() {}

    public func currentAvailability() -> AIModelAvailability {
        #if canImport(FoundationModels) && !targetEnvironment(simulator)
        if #available(iOS 26.0, *) {
            let model = SystemLanguageModel.default
            switch model.availability {
            case .available:
                return .available
            case .unavailable(let reason):
                switch reason {
                case .appleIntelligenceNotEnabled:
                    return .notEnabled
                case .modelNotReady:
                    return .modelNotReady
                default:
                    return .notSupported
                }
            }
        }
        #endif
        return .notSupported
    }
}
