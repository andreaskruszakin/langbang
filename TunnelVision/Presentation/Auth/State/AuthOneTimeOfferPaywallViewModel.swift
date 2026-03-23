import Foundation
import Observation
import RevenueCat
import StoreKit

@MainActor
@Observable
final class AuthOneTimeOfferPaywallViewModel {
    enum IntroEligibility: Equatable {
        case eligible
        case ineligible
        case unknown
    }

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

    private(set) var offerProduct: StoreProduct?
    private(set) var fallbackYearlyProduct: StoreProduct?
    private(set) var monthlyProduct: StoreProduct?
    private(set) var introEligibility: IntroEligibility = .unknown

    private let subscriptionManager: SubscriptionManagerProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let analyticsService: AnalyticsServiceProtocol?

    private let context = "auth_one_time_offer"

    init(
        subscriptionManager: SubscriptionManagerProtocol,
        subscriptionStatusProvider: SubscriptionStatusProviding,
        analyticsService: AnalyticsServiceProtocol?
    ) {
        self.subscriptionManager = subscriptionManager
        self.subscriptionStatusProvider = subscriptionStatusProvider
        self.analyticsService = analyticsService
    }

    var displayProduct: StoreProduct? {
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
        guard let offer = fallbackYearlyProduct?.introductoryDiscount else { return false }
        return offer.paymentMode == .freeTrial
    }

    var trialDurationText: String? {
        guard let offer = fallbackYearlyProduct?.introductoryDiscount,
              offer.paymentMode == .freeTrial else {
            return nil
        }
        return durationText(for: offer.subscriptionPeriod)
    }

    var yearlyPriceText: String {
        fallbackYearlyProduct?.localizedPriceString ?? PaywallPricingFallback.unavailable
    }

    var trialPriceText: String {
        if let offer = offerProduct?.introductoryDiscount,
           offer.paymentMode == .freeTrial {
            return offer.localizedPriceString
        }

        return yearlyPriceText
    }

    var yearlyPricePerMonthText: String {
        guard let product = fallbackYearlyProduct else {
            return PaywallPricingFallback.unavailable
        }

        let monthlyPrice = product.price / 12
        return formatPrice(monthlyPrice, using: product.priceFormatter)
    }

    var originalYearlyPriceText: String? {
        guard let regular = fallbackYearlyProduct else { return nil }

        if let introOffer = offerProduct?.introductoryDiscount {
            let regularValue = NSDecimalNumber(decimal: regular.price).doubleValue
            let introValue = NSDecimalNumber(decimal: introOffer.price).doubleValue
            guard regularValue > introValue else { return nil }
            return regular.localizedPriceString
        }

        if let offer = offerProduct, regular.price > offer.price {
            return regular.localizedPriceString
        }

        return nil
    }

    var savingsText: String? {
        guard let regular = fallbackYearlyProduct else { return nil }

        let regularValue = NSDecimalNumber(decimal: regular.price).doubleValue
        guard regularValue > 0 else { return nil }

        if let introOffer = offerProduct?.introductoryDiscount {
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
              let offer = fallbackYearlyProduct?.introductoryDiscount,
              offer.paymentMode == .freeTrial,
              let endDate = trialEndDate(from: offer.subscriptionPeriod) else {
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

    func loadProductsIfNeeded() {
        guard !productsLoaded && !isLoading else { return }
        Task {
            _ = await refreshActiveSubscriptionStatus()
            await loadProducts()
        }
    }

    func purchase() {
        Task { await purchaseTask(product: selectedPaywallProduct) }
    }

    func restorePurchases() {
        Task { await restoreTask() }
    }

    private func loadProducts() async {
        isLoading = true
        errorMessage = nil

        let ids = [PaywallProductIds.yearlyIntro, PaywallProductIds.yearly, PaywallProductIds.monthly]
        let products = await Purchases.shared.products(ids)

        offerProduct = products.first(where: { $0.productIdentifier == PaywallProductIds.yearlyIntro })
        fallbackYearlyProduct = products.first(where: { $0.productIdentifier == PaywallProductIds.yearly })
        monthlyProduct = products.first(where: { $0.productIdentifier == PaywallProductIds.monthly })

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

    private func purchaseTask(product selectedProduct: StoreProduct?) async {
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
            let (_, customerInfo, userCancelled) = try await Purchases.shared.purchase(product: product)

            if userCancelled {
                analyticsService?.logEvent("paywall_purchase_cancelled", parameters: eventProperties(product: product))
                isPurchasing = false
                return
            }

            purchaseSuccess = true
            let hasActiveEntitlement = applyCustomerInfo(customerInfo)

            if hasActiveEntitlement {
                await subscriptionManager.syncPremiumStatusToDatabase()
            }

            analyticsService?.logEvent("paywall_purchase_succeeded", parameters: eventProperties(product: product))
            analyticsService?.logEvent("subscription_activated", parameters: eventProperties(product: product))

            if shouldPresentFreeTrialMessaging {
                analyticsService?.logEvent("trial_started", parameters: eventProperties(product: product))
            }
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
            let customerInfo = try await Purchases.shared.restorePurchases()
            let restored = applyCustomerInfo(customerInfo)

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
            let customerInfo = try await Purchases.shared.customerInfo(fetchPolicy: .fetchCurrent)
            return applyCustomerInfo(customerInfo)
        } catch {
            return subscriptionStatusProvider.isActive
        }
    }

    @discardableResult
    private func applyCustomerInfo(_ customerInfo: CustomerInfo) -> Bool {
        guard let entitlementID = RevenueCatEntitlementResolver.activeEntitlementID(in: customerInfo) else {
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
              let productId = fallbackYearlyProduct?.productIdentifier else {
            introEligibility = .ineligible
            return
        }

        do {
            let products = try await Product.products(for: [productId])
            guard let product = products.first,
                  let subscription = product.subscription else {
                introEligibility = .unknown
                return
            }

            let eligible = await subscription.isEligibleForIntroOffer
            introEligibility = eligible ? .eligible : .ineligible
        } catch {
            introEligibility = .unknown
        }
    }

    private func durationText(for period: RevenueCat.SubscriptionPeriod) -> String {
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
        @unknown default:
            value = period.value
            unit = "period"
        }

        return "\(value) \(unit)"
    }

    private func trialEndDate(from period: RevenueCat.SubscriptionPeriod) -> Date? {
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
        @unknown default:
            return nil
        }

        return Calendar.current.date(byAdding: component, value: period.value, to: Date.now)
    }

    private func formatPrice(_ amount: Decimal, using formatter: NumberFormatter?) -> String {
        guard let formatter else {
            return NSDecimalNumber(decimal: amount).stringValue
        }

        return formatter.string(from: amount as NSDecimalNumber) ?? NSDecimalNumber(decimal: amount).stringValue
    }

    private var selectedPaywallProduct: StoreProduct? {
        switch selectedPlan {
        case .monthly:
            return monthlyProduct
        case .yearly:
            return fallbackYearlyProduct
        }
    }
}

private extension AuthOneTimeOfferPaywallViewModel {
    func eventProperties(
        product: StoreProduct? = nil,
        extra: [String: Any]? = nil
    ) -> [String: Any] {
        let selectedProductId = product?.productIdentifier
            ?? selectedPaywallProduct?.productIdentifier
            ?? offerProduct?.productIdentifier
            ?? fallbackYearlyProduct?.productIdentifier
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
            properties["product_id"] = product.productIdentifier
            properties["price"] = NSDecimalNumber(decimal: product.price).doubleValue
            properties["currency"] = product.currencyCode ?? "unknown"
            properties["display_price"] = product.localizedPriceString
            properties["has_intro_offer"] = product.introductoryDiscount != nil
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
            return monthlyProduct?.localizedPriceString ?? PaywallPricingFallback.unavailable
        case .yearly:
            return fallbackYearlyProduct?.localizedPriceString ?? PaywallPricingFallback.unavailable
        }
    }

    func pricePerMonth(for plan: PricingPlan) -> String {
        switch plan {
        case .monthly:
            return monthlyProduct?.localizedPriceString ?? PaywallPricingFallback.unavailable
        case .yearly:
            guard let product = fallbackYearlyProduct else {
                return PaywallPricingFallback.unavailable
            }
            return formatPrice(product.price / 12, using: product.priceFormatter)
        }
    }

    func hasFreeTrial(for plan: PricingPlan) -> Bool {
        guard let offer = product(for: plan)?.introductoryDiscount else { return false }
        return offer.paymentMode == .freeTrial
    }

    func disclosureText(for plan: PricingPlan) -> String {
        let recurringPrice = plan == .yearly
            ? "\(displayPrice(for: .yearly)) per year (\(pricePerMonth(for: .yearly))/mo)"
            : "\(displayPrice(for: .monthly))/month"

        guard let offer = product(for: plan)?.introductoryDiscount else {
            return recurringPrice
        }

        switch offer.paymentMode {
        case .freeTrial:
            let trialDuration = durationText(for: offer.subscriptionPeriod)
            return "\(trialDuration) free, then \(recurringPrice)"
        case .payAsYouGo, .payUpFront:
            return "Intro offer, then \(recurringPrice)"
        @unknown default:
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
        guard let offer = product(for: plan)?.introductoryDiscount,
              offer.paymentMode == .freeTrial else {
            return nil
        }

        return durationText(for: offer.subscriptionPeriod)
    }

    private func product(for plan: PricingPlan) -> StoreProduct? {
        switch plan {
        case .monthly:
            return monthlyProduct
        case .yearly:
            return fallbackYearlyProduct
        }
    }
}
