import Foundation

@MainActor
protocol LimitsViewModelFactory {
    func makeLimitsViewModel() -> LimitsViewModel
}
