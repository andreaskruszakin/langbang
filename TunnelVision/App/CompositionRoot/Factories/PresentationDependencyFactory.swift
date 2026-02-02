import Foundation

@MainActor
protocol PresentationDependencyFactory: 
    AnyObject,
    HabitViewModelFactory, 
    AuthViewModelFactory, 
    ProfileViewModelFactory, 
    SettingsViewModelFactory, 
    PaywallViewModelFactory, 
    VisionViewModelFactory,
    SystemServicesFactory {}
