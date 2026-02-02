import Foundation

@MainActor
protocol SettingsViewModelFactory {
    func makeSettingsViewModel() -> SettingsViewModel
}
