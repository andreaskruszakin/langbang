import SwiftUI
import RevenueCat
import Observation

/// Premium status card showing subscription plan and expiration date
struct SettingsPremiumStatusCard: View {
    @State private var viewModel = PremiumStatusViewModel()
    
    var body: some View {
        HStack {
            // Left side - PRO badge
            HStack(spacing: 10) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(.gray)
                
                Text("PRO")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
            }
            
            Spacer()
            
            // Right side - Plan info
            VStack(alignment: .trailing, spacing: 4) {
                Text(viewModel.planName)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.white.opacity(0.9))
                
                if let expirationText = viewModel.expirationText {
                    Text(expirationText)
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .background(Color(red: 0.15, green: 0.15, blue: 0.16))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 16)
        .onAppear {
            viewModel.loadSubscriptionInfo()
        }
    }
}

// MARK: - Premium Status ViewModel

@MainActor
@Observable
final class PremiumStatusViewModel {
    var planName: String = "Premium"
    var expirationText: String?
    
    func loadSubscriptionInfo() {
        Task {
            await fetchSubscriptionDetails()
        }
    }
    
    private func fetchSubscriptionDetails() async {
        do {
            let customerInfo = try await Purchases.shared.customerInfo(fetchPolicy: .fetchCurrent)
            applyCustomerInfo(customerInfo)
        } catch {
            #if DEBUG
            print("[PremiumStatus] Failed to fetch customer info: \(error.localizedDescription)")
            #endif
        }
    }

    private func applyCustomerInfo(_ customerInfo: CustomerInfo) {
        let activeSubscriptions = customerInfo.activeSubscriptions

        if activeSubscriptions.contains(PaywallProductIds.yearly)
            || activeSubscriptions.contains(PaywallProductIds.yearlyIntro) {
            planName = "Yearly Plan"
        } else if activeSubscriptions.contains(PaywallProductIds.monthly) {
            planName = "Monthly Plan"
        } else {
            planName = "Premium"
        }

        if let entitlementID = RevenueCatEntitlementResolver.activeEntitlementID(in: customerInfo),
           let expirationDate = customerInfo.expirationDate(forEntitlement: entitlementID) {
            expirationText = "Until \(expirationDate.toMonthDayString())"
        } else {
            expirationText = nil
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        SettingsPremiumStatusCard()
    }
}
