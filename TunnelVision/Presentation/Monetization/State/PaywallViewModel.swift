import SwiftUI
import Observation

// MARK: - Pricing Fallback Text

enum PaywallPricingFallback {
    static let unavailable = "--"
    static let loadErrorMessage = "Unable to load subscription options. Please try again."
}

// MARK: - Paywall View Model

@MainActor
@Observable
final class PaywallViewModel {

    // MARK: - Published Properties

    var selectedPlan: PricingPlan = .yearly
    var isLoading: Bool = false
    var isPurchasing: Bool = false
    var errorMessage: String?
    var purchaseSuccess: Bool = false
    var hasActiveSubscription: Bool = false

    private(set) var yearlyProduct: SubscriptionProductInfo?
    private(set) var monthlyProduct: SubscriptionProductInfo?
    private(set) var currentOffering: SubscriptionOfferingInfo?

    private let subscriptionManager: SubscriptionManagerProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let subscriptionStorefront: SubscriptionStorefrontProtocol
    private let analyticsService: AnalyticsServiceProtocol?
    private var paywallContext: String = "unknown"

    // MARK: - Computed Properties

    var isPremium: Bool {
        subscriptionStatusProvider.isActive
    }

    var productsLoaded: Bool {
        yearlyProduct != nil || monthlyProduct != nil
    }

    var canPurchaseSelectedPlan: Bool {
        !hasActiveSubscription && selectedProduct != nil
    }

    // MARK: - Init

    init(
        subscriptionManager: SubscriptionManagerProtocol,
        subscriptionStatusProvider: SubscriptionStatusProviding,
        subscriptionStorefront: SubscriptionStorefrontProtocol,
        analyticsService: AnalyticsServiceProtocol?
    ) {
        self.subscriptionManager = subscriptionManager
        self.subscriptionStatusProvider = subscriptionStatusProvider
        self.subscriptionStorefront = subscriptionStorefront
        self.analyticsService = analyticsService
    }

    func trackPaywallViewed(context: String) {
        paywallContext = context
        analyticsService?.logEvent("paywall_viewed", parameters: eventProperties())
    }

    func trackPaywallClosed() {
        analyticsService?.logEvent("paywall_closed", parameters: eventProperties())
    }

    func handlePaywallPresented(context: String) {
        subscriptionStorefront.setAttributionAttributes([
            "last_custom_paywall_context": context,
            "custom_paywall_visible": "true"
        ])
        trackPaywallViewed(context: context)
        loadProductsIfNeeded()
    }

    func handlePaywallDismissed() {
        subscriptionStorefront.setAttributionAttributes([
            "custom_paywall_visible": "false"
        ])
        trackPaywallClosed()
    }

    /// Call this when the paywall view appears.
    func loadProductsIfNeeded() {
        guard !productsLoaded && !isLoading else { return }
        Task {
            _ = await refreshActiveSubscriptionStatus()
            await loadProducts()
        }
    }

    // MARK: - Product Loading

    func loadProducts() async {
        isLoading = true
        errorMessage = nil

        do {
            let offering = try await subscriptionStorefront.currentOffering()

            guard let offering else {
                yearlyProduct = nil
                monthlyProduct = nil
                errorMessage = PaywallPricingFallback.loadErrorMessage
                isLoading = false
                return
            }

            currentOffering = offering
            yearlyProduct = offering.yearlyProduct
            monthlyProduct = offering.monthlyProduct

            if selectedProduct == nil, monthlyProduct != nil {
                selectedPlan = .monthly
            }

            #if DEBUG
            print("[PaywallVM] Offering: \(offering.identifier)")
            #endif

            if yearlyProduct == nil && monthlyProduct == nil {
                errorMessage = PaywallPricingFallback.loadErrorMessage
            }
        } catch {
            #if DEBUG
            print("[PaywallVM] Failed to load offerings: \(error.localizedDescription)")
            #endif
            errorMessage = PaywallPricingFallback.loadErrorMessage
        }

        isLoading = false
    }

    // MARK: - Purchase

    func purchase() async {
        if isPurchasing {
            return
        }

        if hasActiveSubscription || isPremium {
            errorMessage = "You already have an active subscription."
            return
        }

        guard let product = selectedProduct else {
            errorMessage = PaywallPricingFallback.loadErrorMessage
            return
        }

        isPurchasing = true
        errorMessage = nil
        analyticsService?.logEvent("paywall_purchase_started", parameters: eventProperties(product: product))

        do {
            let result = try await subscriptionStorefront.purchase(productID: product.id)

            if result.userCancelled {
                analyticsService?.logEvent("paywall_purchase_cancelled", parameters: eventProperties(product: product))
                isPurchasing = false
                return
            }

            purchaseSuccess = true
            let hasActiveEntitlement = applyCustomerState(result.customerState)

            if hasActiveEntitlement {
                await syncPremiumStatusToDatabase()
            }

            analyticsService?.logEvent("paywall_purchase_succeeded", parameters: eventProperties(product: product))
            analyticsService?.logEvent("subscription_activated", parameters: eventProperties(product: product))

            if product.introOffer?.paymentMode == .freeTrial {
                analyticsService?.logEvent("trial_started", parameters: eventProperties(product: product))
            }
        } catch is CancellationError {
            analyticsService?.logEvent("paywall_purchase_cancelled", parameters: eventProperties(product: product))
        } catch {
            errorMessage = "Purchase failed: \(error.localizedDescription)"
            analyticsService?.logEvent(
                "paywall_purchase_failed",
                parameters: eventProperties(product: product, extra: ["error": error.localizedDescription])
            )
            #if DEBUG
            print("[PaywallVM] Purchase error: \(error.localizedDescription)")
            #endif
        }

        isPurchasing = false
    }

    func continueAction() {
        Task { await purchase() }
    }

    // MARK: - Restore Purchases

    func restorePurchases() {
        Task { await restore() }
    }

    private func restore() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        analyticsService?.logEvent("paywall_restore_started", parameters: eventProperties())

        do {
            let customerState = try await subscriptionStorefront.restorePurchases()
            let restored = applyCustomerState(customerState)

            if restored {
                purchaseSuccess = true
                await syncPremiumStatusToDatabase()
                analyticsService?.logEvent("paywall_restore_succeeded", parameters: eventProperties())
            } else {
                errorMessage = "No purchases to restore"
                analyticsService?.logEvent("paywall_restore_no_purchases", parameters: eventProperties())
            }
        } catch {
            errorMessage = "Restore failed: \(error.localizedDescription)"
            analyticsService?.logEvent(
                "paywall_restore_failed",
                parameters: eventProperties(extra: ["error": error.localizedDescription])
            )
            #if DEBUG
            print("[PaywallVM] Restore error: \(error.localizedDescription)")
            #endif
        }

        isLoading = false
    }

    // MARK: - Helpers

    func selectPlan(_ plan: PricingPlan) {
        guard selectedPlan != plan else { return }
        selectedPlan = plan
        analyticsService?.logEvent("paywall_plan_selected", parameters: eventProperties())
    }

    @discardableResult
    private func refreshActiveSubscriptionStatus() async -> Bool {
        do {
            let customerState = try await subscriptionStorefront.refreshCustomerState()
            return applyCustomerState(customerState)
        } catch {
            #if DEBUG
            print("[PaywallVM] Failed to refresh customer info: \(error.localizedDescription)")
            #endif
            return isPremium
        }
    }

    @discardableResult
    private func applyCustomerState(_ customerState: SubscriptionCustomerState) -> Bool {
        guard let entitlementID = customerState.activeEntitlementID else {
            hasActiveSubscription = false
            subscriptionStatusProvider.setInactive()
            return false
        }

        hasActiveSubscription = true
        subscriptionStatusProvider.setActive(entitlementId: entitlementID)
        return true
    }

    private func syncPremiumStatusToDatabase() async {
        await subscriptionManager.syncPremiumStatusToDatabase()
    }

    private var selectedProduct: SubscriptionProductInfo? {
        switch selectedPlan {
        case .yearly:
            return yearlyProduct
        case .monthly:
            return monthlyProduct
        }
    }

    // MARK: - Pricing Plan

    enum PricingPlan: CaseIterable {
        case yearly
        case monthly

        var productId: String {
            switch self {
            case .yearly: return PaywallProductIds.yearly
            case .monthly: return PaywallProductIds.monthly
            }
        }

        var title: String {
            switch self {
            case .yearly: return "Yearly"
            case .monthly: return "Monthly"
            }
        }
    }
}

private extension PaywallViewModel {
    func eventProperties(product: SubscriptionProductInfo? = nil, extra: [String: Any]? = nil) -> [String: Any] {
        var properties: [String: Any] = [
            "context": paywallContext,
            "selected_plan": selectedPlan.title.lowercased(),
            "selected_plan_product_id": selectedPlan.productId
        ]

        if let product {
            properties["product_id"] = product.id
            properties["price"] = NSDecimalNumber(decimal: product.price).doubleValue
            properties["currency"] = product.currencyCode ?? "unknown"
            properties["display_price"] = product.localizedPrice
            properties["has_intro_offer"] = product.introOffer != nil
        }

        extra?.forEach { key, value in
            properties[key] = value
        }

        return properties
    }
}

// MARK: - Pricing Display (with Placeholders)

extension PaywallViewModel {

    func displayPrice(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            return yearlyProduct?.localizedPrice ?? PaywallPricingFallback.unavailable
        case .monthly:
            return monthlyProduct?.localizedPrice ?? PaywallPricingFallback.unavailable
        }
    }

    func pricePerMonth(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            if let product = yearlyProduct {
                let monthly = product.price / 12
                return formatPrice(monthly, currencyCode: product.currencyCode)
            }
            return PaywallPricingFallback.unavailable
        case .monthly:
            return monthlyProduct?.localizedPrice ?? PaywallPricingFallback.unavailable
        }
    }

    func pricePerDay(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            if let product = yearlyProduct {
                let daily = product.price / 365
                return formatPrice(daily, currencyCode: product.currencyCode)
            }
            return PaywallPricingFallback.unavailable
        case .monthly:
            if let product = monthlyProduct {
                let daily = product.price / 30
                return formatPrice(daily, currencyCode: product.currencyCode)
            }
            return PaywallPricingFallback.unavailable
        }
    }

    func priceHeaderText(for plan: PricingPlan) -> String {
        let perDay = pricePerDay(for: plan)
        let total = displayPrice(for: plan)
        let period = plan == .yearly ? "year" : "month"
        return "\(perDay)/day (\(total)/\(period))"
    }

    func periodText(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            if let product = yearlyProduct {
                return "\(product.localizedPrice)/year"
            }
            return "\(PaywallPricingFallback.unavailable)/year"
        case .monthly:
            if let product = monthlyProduct {
                return "\(product.localizedPrice)/month"
            }
            return "\(PaywallPricingFallback.unavailable)/month"
        }
    }

    func hasFreeTrial(for plan: PricingPlan) -> Bool {
        guard let offer = product(for: plan)?.introOffer else { return false }
        return offer.paymentMode == .freeTrial
    }

    func trialLabel(for plan: PricingPlan) -> String? {
        guard let offer = product(for: plan)?.introOffer else { return nil }

        switch offer.paymentMode {
        case .freeTrial:
            return "\(durationText(for: offer.period)) free"
        case .payAsYouGo, .payUpFront:
            return "Intro: \(offer.localizedPrice)"
        case .unknown:
            return "Intro offer"
        }
    }

    func billingDisclosureText(for plan: PricingPlan) -> String {
        let recurringPrice = periodText(for: plan)
        guard let offer = product(for: plan)?.introOffer else {
            return "Subscription auto-renews at \(recurringPrice) unless canceled at least 24 hours before the end of the current period."
        }

        switch offer.paymentMode {
        case .freeTrial:
            let trialDuration = durationText(for: offer.period)
            return "Free for \(trialDuration), then \(recurringPrice). Subscription auto-renews unless canceled at least 24 hours before the end of the trial."
        case .payAsYouGo, .payUpFront:
            return "Introductory offer applies first, then \(recurringPrice). Subscription auto-renews unless canceled at least 24 hours before the end of the current period."
        case .unknown:
            return "Subscription auto-renews at \(recurringPrice) unless canceled at least 24 hours before the end of the current period."
        }
    }

    private func formatPrice(_ amount: Decimal, currencyCode: String?) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = .current
        formatter.currencyCode = currencyCode
        return formatter.string(from: amount as NSDecimalNumber) ?? NSDecimalNumber(decimal: amount).stringValue
    }

    private func product(for plan: PricingPlan) -> SubscriptionProductInfo? {
        switch plan {
        case .yearly:
            return yearlyProduct
        case .monthly:
            return monthlyProduct
        }
    }

    private func durationText(for period: SubscriptionPeriodInfo) -> String {
        let unit: String
        switch period.unit {
        case .day:
            unit = period.value == 1 ? "day" : "days"
        case .week:
            unit = period.value == 1 ? "week" : "weeks"
        case .month:
            unit = period.value == 1 ? "month" : "months"
        case .year:
            unit = period.value == 1 ? "year" : "years"
        case .unknown:
            unit = "period"
        }

        return "\(period.value) \(unit)"
    }
}
