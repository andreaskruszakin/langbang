import Foundation

@MainActor
protocol PaywallViewModelFactory {
    func makePaywallViewModel() -> PaywallViewModel
}
