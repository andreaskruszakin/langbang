import Foundation
import Observation

@MainActor
@Observable
final class AuthOneTimeOfferPaywallViewModel {
    enum PricingPlan: CaseIterable {
        case monthly
        case yearly

        var title: String {
            switch self {
            case .monthly:
                return "Monthly"
            case .yearly:
                return "Yearly"
            }
        }

        var productId: String {
            switch self {
            case .monthly:
                return PaywallProductIds.monthly
            case .yearly:
                return PaywallProductIds.yearly
            }
        }
    }

    var isLoading = false
    var isPurchasing = false
    var errorMessage: String?
    var purchaseSuccess = false
    var hasActiveSubscription = false
    var selectedPlan: PricingPlan = .yearly

    private(set) var offerProduct: SubscriptionProductInfo?
    private(set) var fallbackYearlyProduct: SubscriptionProductInfo?
    private(set) var monthlyProduct: SubscriptionProductInfo?
    private(set) var introEligibility: SubscriptionIntroEligibility = .unknown

    private let subscriptionManager: SubscriptionManagerProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let subscriptionStorefront: SubscriptionStorefrontProtocol
    private let analyticsService: AnalyticsServiceProtocol?

    private let context = "auth_one_time_offer"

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

    var displayProduct: SubscriptionProductInfo? {
        // One-time-offer paywall should always prioritize the dedicated intro SKU
        // and only fall back to regular yearly if intro is unavailable.
        offerProduct ?? fallbackYearlyProduct
    }

    var productsLoaded: Bool {
        displayProduct != nil || monthlyProduct != nil
    }

    var canPurchase: Bool {
        !hasActiveSubscription && selectedPaywallProduct != nil
    }
    
    var hasConfiguredFreeTrial: Bool {
        guard let offer = displayProduct?.introOffer else { return false }
        return offer.paymentMode == .freeTrial
    }

    var trialDurationText: String? {
        guard let offer = displayProduct?.introOffer,
              offer.paymentMode == .freeTrial else {
            return nil
        }
        return durationText(for: offer.period)
    }

    var yearlyPriceText: String {
        displayProduct?.localizedPrice ?? PaywallPricingFallback.unavailable
    }

    var trialPriceText: String {
        if let offer = offerProduct?.introOffer,
           offer.paymentMode == .freeTrial {
            return offer.localizedPrice
        }

        return yearlyPriceText
    }

    var yearlyPricePerMonthText: String {
        guard let product = displayProduct else {
            return PaywallPricingFallback.unavailable
        }

        let monthlyPrice = product.price / 12
        return formatPrice(roundDownToTenCents(monthlyPrice), currencyCode: product.currencyCode)
    }

    var originalYearlyPriceText: String? {
        guard let regular = fallbackYearlyProduct else { return nil }

        if let introOffer = offerProduct?.introOffer {
            let regularValue = NSDecimalNumber(decimal: regular.price).doubleValue
            let introValue = NSDecimalNumber(decimal: introOffer.price).doubleValue
            guard regularValue > introValue else { return nil }
            return regular.localizedPrice
        }

        if let offer = offerProduct, regular.price > offer.price {
            return regular.localizedPrice
        }

        return nil
    }

    var savingsText: String? {
        guard let regular = fallbackYearlyProduct else { return nil }

        let regularValue = NSDecimalNumber(decimal: regular.price).doubleValue
        guard regularValue > 0 else { return nil }

        if let introOffer = offerProduct?.introOffer {
            let introValue = NSDecimalNumber(decimal: introOffer.price).doubleValue
            guard regularValue > introValue else { return nil }
            let savingsPercent = Int(((regularValue - introValue) / regularValue * 100).rounded())
            guard savingsPercent > 0 else { return nil }
            return "save \(savingsPercent)%"
        }

        guard let offer = offerProduct else { return nil }
        let offerValue = NSDecimalNumber(decimal: offer.price).doubleValue
        guard regularValue > offerValue else { return nil }

        let savingsPercent = Int(((regularValue - offerValue) / regularValue * 100).rounded())
        guard savingsPercent > 0 else { return nil }
        return "save \(savingsPercent)%"
    }

    var trialEndDateText: String? {
        guard shouldPresentFreeTrialMessaging,
              let offer = displayProduct?.introOffer,
              offer.paymentMode == .freeTrial,
              let endDate = trialEndDate(from: offer.period) else {
            return nil
        }

        return endDate.formatted(date: .abbreviated, time: .omitted)
    }

    var shouldPresentFreeTrialMessaging: Bool {
        // Keep messaging tied to intro SKU configuration, not runtime eligibility checks.
        // Eligibility probes can be flaky in sandbox and should not rewrite shown pricing.
        hasConfiguredFreeTrial
    }

    var headlineText: String {
        "Start your 7-day FREE trial to continue"
    }

    var topBadgeText: String {
        "One-time offer applied"
    }

    var ctaTitle: String {
        if hasActiveSubscription {
            return "Continue"
        }
        if isLoading && !productsLoaded {
            return "Loading offer..."
        }
        if let trialTitle = trialCTAStartTitle(for: selectedPlan) {
            return trialTitle
        }
        return "Continue with \(selectedPlan.title)"
    }

    var pitchCTATitle: String {
        if hasActiveSubscription {
            return "Continue"
        }
        if isLoading && !productsLoaded {
            return "Loading offer..."
        }
        return "Try for \(trialPriceText)"
    }

    var pitchCTASubtitle: String {
        let yearlyPrice = yearlyPriceText
        let monthlyPrice = yearlyPricePerMonthText

        if shouldPresentFreeTrialMessaging, let trialDurationText {
            if monthlyPrice == PaywallPricingFallback.unavailable {
                return "\(trialDurationText) free, then \(yearlyPrice) per year"
            }
            return "\(trialDurationText) free, then \(yearlyPrice) per year (\(monthlyPrice)/mo)"
        }

        if monthlyPrice == PaywallPricingFallback.unavailable {
            return "\(yearlyPrice) per year"
        }
        return "\(yearlyPrice) per year (\(monthlyPrice)/mo)"
    }

    var offerFootnoteText: String {
        "Offer expires when you exit this screen!"
    }

    func trackPaywallViewed() {
        analyticsService?.logEvent("paywall_viewed", parameters: eventProperties())
    }

    func trackPaywallClosed() {
        analyticsService?.logEvent("paywall_closed", parameters: eventProperties())
    }

    func handlePaywallPresented() {
        subscriptionStorefront.setAttributionAttributes([
            "last_custom_paywall_context": context,
            "custom_paywall_visible": "true"
        ])
        trackPaywallViewed()
        loadProductsIfNeeded()
    }

    func handlePaywallDismissed() {
        subscriptionStorefront.setAttributionAttributes([
            "custom_paywall_visible": "false"
        ])
        trackPaywallClosed()
    }

    func loadProductsIfNeeded() {
        guard !productsLoaded && !isLoading else { return }
        Task {
            _ = await refreshActiveSubscriptionStatus()
            await loadProducts()
        }
    }

    func purchase() {
        guard !isPurchasing else { return }
        Task { await purchaseTask(product: selectedPaywallProduct) }
    }

    func restorePurchases() {
        guard !isLoading else { return }
        Task { await restoreTask() }
    }

    private func loadProducts() async {
        isLoading = true
        errorMessage = nil

        let ids = [PaywallProductIds.yearlyIntro, PaywallProductIds.yearly, PaywallProductIds.monthly]
        let products = await subscriptionStorefront.fetchProducts(ids: ids)

        offerProduct = products.first(where: { $0.id == PaywallProductIds.yearlyIntro })
        fallbackYearlyProduct = products.first(where: { $0.id == PaywallProductIds.yearly })
        monthlyProduct = products.first(where: { $0.id == PaywallProductIds.monthly })

        if displayProduct == nil && monthlyProduct == nil {
            errorMessage = PaywallPricingFallback.loadErrorMessage
            isLoading = false
            return
        }

        await refreshIntroEligibility()
        isLoading = false
    }

    func selectPlan(_ plan: PricingPlan) {
        guard selectedPlan != plan else { return }
        selectedPlan = plan
        analyticsService?.logEvent("paywall_plan_selected", parameters: eventProperties())
    }

    private func purchaseTask(product selectedProduct: SubscriptionProductInfo?) async {
        if hasActiveSubscription || subscriptionStatusProvider.isActive {
            purchaseSuccess = true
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
                await subscriptionManager.syncPremiumStatusToDatabase()
            }

            analyticsService?.logEvent("paywall_purchase_succeeded", parameters: eventProperties(product: product))
            analyticsService?.logEvent("subscription_activated", parameters: eventProperties(product: product))

            if shouldPresentFreeTrialMessaging {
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
        }

        isPurchasing = false
    }

    private func restoreTask() async {
        isLoading = true
        errorMessage = nil
        analyticsService?.logEvent("paywall_restore_started", parameters: eventProperties())

        do {
            let customerState = try await subscriptionStorefront.restorePurchases()
            let restored = applyCustomerState(customerState)

            if restored {
                purchaseSuccess = true
                await subscriptionManager.syncPremiumStatusToDatabase()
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
        }

        isLoading = false
    }

    @discardableResult
    private func refreshActiveSubscriptionStatus() async -> Bool {
        do {
            let customerState = try await subscriptionStorefront.refreshCustomerState()
            return applyCustomerState(customerState)
        } catch {
            return subscriptionStatusProvider.isActive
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

    private func refreshIntroEligibility() async {
        guard hasConfiguredFreeTrial,
              let productId = displayProduct?.id else {
            introEligibility = .ineligible
            return
        }

        introEligibility = await subscriptionStorefront.introEligibility(for: productId)
    }

    private func durationText(for period: SubscriptionPeriodInfo) -> String {
        let unit: String
        let value: Int
        switch period.unit {
        case .day:
            value = period.value
            unit = period.value == 1 ? "day" : "days"
        case .week:
            value = period.value * 7
            unit = value == 1 ? "day" : "days"
        case .month:
            value = period.value
            unit = period.value == 1 ? "month" : "months"
        case .year:
            value = period.value
            unit = period.value == 1 ? "year" : "years"
        case .unknown:
            value = period.value
            unit = "period"
        }

        return "\(value) \(unit)"
    }

    private func trialEndDate(from period: SubscriptionPeriodInfo) -> Date? {
        let component: Calendar.Component
        switch period.unit {
        case .day:
            component = .day
        case .week:
            component = .weekOfYear
        case .month:
            component = .month
        case .year:
            component = .year
        case .unknown:
            return nil
        }

        return Calendar.current.date(byAdding: component, value: period.value, to: Date.now)
    }

    private func roundDownToTenCents(_ amount: Decimal) -> Decimal {
        var value = amount * 10
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 0, .down)
        return rounded / 10
    }

    private func formatPrice(_ amount: Decimal, currencyCode: String?) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = .current
        formatter.currencyCode = currencyCode
        return formatter.string(from: amount as NSDecimalNumber) ?? NSDecimalNumber(decimal: amount).stringValue
    }

    private var selectedPaywallProduct: SubscriptionProductInfo? {
        switch selectedPlan {
        case .monthly:
            return monthlyProduct
        case .yearly:
            return displayProduct
        }
    }
}

private extension AuthOneTimeOfferPaywallViewModel {
    func eventProperties(
        product: SubscriptionProductInfo? = nil,
        extra: [String: Any]? = nil
    ) -> [String: Any] {
        let selectedProductId = product?.id
            ?? selectedPaywallProduct?.id
            ?? offerProduct?.id
            ?? fallbackYearlyProduct?.id
            ?? PaywallProductIds.yearly
        let selectedPlan: String
        switch selectedProductId {
        case PaywallProductIds.monthly:
            selectedPlan = "monthly"
        case PaywallProductIds.yearlyIntro:
            selectedPlan = "yearly_intro"
        default:
            selectedPlan = "yearly"
        }

        var properties: [String: Any] = [
            "context": context,
            "selected_plan": selectedPlan,
            "selected_plan_product_id": selectedProductId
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

extension AuthOneTimeOfferPaywallViewModel {
    func displayPrice(for plan: PricingPlan) -> String {
        switch plan {
        case .monthly:
            return monthlyProduct?.localizedPrice ?? PaywallPricingFallback.unavailable
        case .yearly:
            return displayProduct?.localizedPrice ?? PaywallPricingFallback.unavailable
        }
    }

    func pricePerMonth(for plan: PricingPlan) -> String {
        switch plan {
        case .monthly:
            return monthlyProduct?.localizedPrice ?? PaywallPricingFallback.unavailable
        case .yearly:
            guard let product = displayProduct else {
                return PaywallPricingFallback.unavailable
            }
            return formatPrice(roundDownToTenCents(product.price / 12), currencyCode: product.currencyCode)
        }
    }

    func hasFreeTrial(for plan: PricingPlan) -> Bool {
        guard let offer = product(for: plan)?.introOffer else { return false }
        return offer.paymentMode == .freeTrial
    }

    func disclosureText(for plan: PricingPlan) -> String {
        let recurringPrice = plan == .yearly
            ? "\(displayPrice(for: .yearly)) per year (\(pricePerMonth(for: .yearly))/mo)"
            : "\(displayPrice(for: .monthly))/month"

        guard let offer = product(for: plan)?.introOffer else {
            return recurringPrice
        }

        switch offer.paymentMode {
        case .freeTrial:
            let trialDuration = durationText(for: offer.period)
            return "\(trialDuration) free, then \(recurringPrice)"
        case .payAsYouGo, .payUpFront:
            return "Intro offer, then \(recurringPrice)"
        case .unknown:
            return recurringPrice
        }
    }

    func trialBadgeTitle(for plan: PricingPlan) -> String? {
        switch plan {
        case .monthly:
            return nil
        case .yearly:
            guard let duration = trialDurationText(for: .yearly) else { return nil }
            return "\(duration.uppercased()) FREE"
        }
    }

    private func trialCTAStartTitle(for plan: PricingPlan) -> String? {
        guard let duration = trialDurationText(for: plan) else { return nil }
        return "Start My \(duration.replacingOccurrences(of: " ", with: "-")) Free Trial"
    }

    private func trialDurationText(for plan: PricingPlan) -> String? {
        guard let offer = product(for: plan)?.introOffer,
              offer.paymentMode == .freeTrial else {
            return nil
        }

        return durationText(for: offer.period)
    }

    private func product(for plan: PricingPlan) -> SubscriptionProductInfo? {
        switch plan {
        case .monthly:
            return monthlyProduct
        case .yearly:
            return displayProduct
        }
    }
}
