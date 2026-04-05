import Foundation

@MainActor
protocol PresentationDependencyFactory: AnyObject {
    var habits: HabitViewModelFactory { get }
    var auth: AuthViewModelFactory { get }
    var profile: ProfileViewModelFactory { get }
    var settings: SettingsViewModelFactory { get }
    var paywall: PaywallViewModelFactory { get }
    var visions: VisionViewModelFactory { get }
    var limits: LimitsViewModelFactory { get }
    var system: SystemServicesFactory { get }
    
    var userFacade: UserFacadeProtocol { get }
    var visionFacade: VisionFacadeProtocol { get }
}
