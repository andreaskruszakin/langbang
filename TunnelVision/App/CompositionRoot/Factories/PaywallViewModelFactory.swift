import Foundation

@MainActor
protocol PaywallViewModelFactory {
    func makePaywallViewModel() -> PaywallViewModel
    func makeAuthOneTimeOfferPaywallViewModel() -> AuthOneTimeOfferPaywallViewModel
}
