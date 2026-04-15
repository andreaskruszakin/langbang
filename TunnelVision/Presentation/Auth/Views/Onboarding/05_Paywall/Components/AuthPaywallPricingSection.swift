import SwiftUI

// MARK: - Pricing Section

struct AuthPaywallPricingSection: View {
    let monthlyPriceText: String
    let monthlySubtitleText: String
    let yearlyPriceText: String
    let yearlySubtitleText: String
    let yearlyBadgeText: String?
    let selectedPlan: PaywallViewModel.PricingPlan
    let onSelectPlan: (PaywallViewModel.PricingPlan) -> Void
    let onRestore: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            pricingCard(
                title: "1 month",
                subtitle: monthlySubtitleText,
                price: monthlyPriceText,
                isSelected: selectedPlan == .monthly,
                badgeText: nil
            ) {
                onSelectPlan(.monthly)
            }

            pricingCard(
                title: "12 months",
                subtitle: yearlySubtitleText,
                price: yearlyPriceText,
                isSelected: selectedPlan == .yearly,
                badgeText: yearlyBadgeText
            ) {
                onSelectPlan(.yearly)
            }

            if let onRestore {
                AuthPaywallDashedSeparator()

                supportAction(
                    title: "Restore Plus",
                    systemImage: "arrow.counterclockwise",
                    action: onRestore
                )
            }
        }
    }

    private func pricingCard(
        title: String,
        subtitle: String,
        price: String,
        isSelected: Bool,
        badgeText: String?,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)

                    Text(subtitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.46))
                }

                Spacer(minLength: 8)

                Text(price)
                    .font(.headline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .multilineTextAlignment(.trailing)
                    .frame(maxHeight: .infinity, alignment: .center)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(red: 0.09, green: 0.09, blue: 0.1))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(
                                isSelected ? Color(red: 0.47, green: 0.77, blue: 1.0) : Color.white.opacity(0.05),
                                lineWidth: isSelected ? 2 : 1
                            )
                    }
            )
            .scaleEffect(isSelected ? 1.015 : 1.0)
            .overlay(alignment: .topTrailing) {
                if let badgeText {
                    Text(badgeText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.black.opacity(0.85))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.white)
                        )
                        .offset(x: -18, y: -11)
                }
            }
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: isSelected)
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
