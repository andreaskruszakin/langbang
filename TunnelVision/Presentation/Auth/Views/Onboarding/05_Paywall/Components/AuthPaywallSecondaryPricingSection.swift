import SwiftUI

// MARK: - Secondary Pricing Section

struct AuthPaywallSecondaryPricingSection: View {
    let monthlyPriceText: String
    let monthlySubtitleText: String
    let yearlyPriceText: String
    let yearlySubtitleText: String
    let yearlyBadgeText: String?
    let selectedPlan: PaywallViewModel.PricingPlan
    let onSelectPlan: (PaywallViewModel.PricingPlan) -> Void
    let onRestore: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            AuthPaywallPricingSection(
                monthlyPriceText: monthlyPriceText,
                monthlySubtitleText: monthlySubtitleText,
                yearlyPriceText: yearlyPriceText,
                yearlySubtitleText: yearlySubtitleText,
                yearlyBadgeText: yearlyBadgeText,
                selectedPlan: selectedPlan,
                onSelectPlan: onSelectPlan,
                onRestore: nil
            )

            AuthPaywallDashedSeparator()

            supportAction(
                title: "Restore Plus",
                systemImage: "arrow.counterclockwise",
                action: onRestore
            )
        }
    }

    private func supportAction(title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.footnote.weight(.bold))

                Text(title)
                    .font(.headline.weight(.semibold))
            }
            .foregroundStyle(.white.opacity(0.72))
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
    }
}
