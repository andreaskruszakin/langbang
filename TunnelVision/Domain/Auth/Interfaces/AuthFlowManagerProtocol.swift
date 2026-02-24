import Foundation

@MainActor
public protocol AuthFlowManagerProtocol: AnyObject {
    var currentState: AuthState { get set }
    var sessionData: OnboardingSessionData { get set }
    
    func proceed(to nextState: AuthState)
    func continueOnboarding()
    func skipOnboardingStep()
    func goBackOnboarding()
    func reset()
}
