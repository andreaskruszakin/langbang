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
    private(set) var introEligibilityByProductID: [String: SubscriptionIntroEligibility] = [:]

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

            let introProducts = await subscriptionStorefront.fetchProducts(ids: [PaywallProductIds.yearlyIntro])
            if let introProduct = introProducts.first {
                yearlyProduct = introProduct
            }

            await refreshIntroEligibility()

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

            if introEligibilityByProductID[product.id] == .eligible,
               product.introOffer?.paymentMode == .freeTrial {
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

    private func refreshIntroEligibility() async {
        let productIDs = [yearlyProduct?.id, monthlyProduct?.id].compactMap { $0 }
        guard !productIDs.isEmpty else {
            introEligibilityByProductID = [:]
            return
        }

        var updatedEligibility: [String: SubscriptionIntroEligibility] = [:]
        for productID in productIDs {
            updatedEligibility[productID] = await subscriptionStorefront.introEligibility(for: productID)
        }
        introEligibilityByProductID = updatedEligibility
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

        var marketingTitle: String {
            switch self {
            case .yearly: return "12 months"
            case .monthly: return "1 month"
            }
        }
    }
}

private extension PaywallViewModel {
    func eventProperties(product: SubscriptionProductInfo? = nil, extra: [String: Any]? = nil) -> [String: Any] {
        let selectedPlanProductID = selectedProduct?.id ?? selectedPlan.productId
        var properties: [String: Any] = [
            "context": paywallContext,
            "selected_plan": selectedPlan.title.lowercased(),
            "selected_plan_product_id": selectedPlanProductID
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

    func ctaTitle(for plan: PricingPlan) -> String {
        if hasActiveSubscription {
            return "Manage subscription"
        }
        if isLoading && !productsLoaded {
            return "Loading options..."
        }
        if let trialDuration = trialDurationText(for: plan) {
            return "Try free for \(trialDuration)"
        }
        return "Continue with \(plan.marketingTitle)"
    }

    func ctaSubtitle(for plan: PricingPlan) -> String? {
        guard !hasActiveSubscription else { return nil }

        let recurringPrice = periodText(for: plan)
        if trialDurationText(for: plan) != nil {
            return "Then \(recurringPrice)"
        }

        return recurringPrice
    }

    func trialNoticeText(for plan: PricingPlan) -> String? {
        guard let trialDuration = trialDurationText(for: plan) else { return nil }
        let formattedDuration = hyphenatedDurationText(trialDuration)
        return "We’ll notify you 24h before your \(formattedDuration) trial ends."
    }

    func pricingSubtitle(for plan: PricingPlan) -> String {
        "Cancel anytime"
    }

    func onboardingLegalDescription(monthlyPriceText: String, yearlyPriceText: String) -> String {
        let monthlySummary = legalIntroOfferSummary(for: .monthly, recurringPriceText: monthlyPriceText)
        let yearlySummary = legalIntroOfferSummary(for: .yearly, recurringPriceText: yearlyPriceText)

        var sections: [String] = [
            "TunnelVision offers auto-renewable subscriptions: \(monthlyPriceText) or \(yearlyPriceText)."
        ]

        let introSummaries = [monthlySummary, yearlySummary].compactMap { $0 }
        if !introSummaries.isEmpty {
            sections.append(introSummaries.joined(separator: " "))
        }

        sections.append(
            "After any applicable free trial or introductory period, your Apple ID account will be charged the recurring subscription price. Subscriptions renew automatically unless canceled at least 24 hours before the end of the current period. Renewal is charged within 24 hours before the current period ends, and you can manage or cancel subscriptions in Apple ID settings."
        )
        sections.append("Prices vary by storefront and local currency.")

        return sections.joined(separator: "\n\n")
    }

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
                let rounded = roundDownToTenCents(monthly)
                return formatPrice(rounded, currencyCode: product.currencyCode)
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
        guard let offer = eligibleIntroOffer(for: plan) else { return false }
        return offer.paymentMode == .freeTrial
    }

    func trialLabel(for plan: PricingPlan) -> String? {
        guard let offer = configuredIntroOffer(for: plan) else { return nil }

        switch introEligibility(for: plan) {
        case .eligible:
            switch offer.paymentMode {
            case .freeTrial:
                return "\(durationText(for: offer.period)) free"
            case .payAsYouGo, .payUpFront:
                return "Intro: \(offer.localizedPrice)"
            case .unknown:
                return "Intro offer"
            }
        case .unknown:
            switch offer.paymentMode {
            case .freeTrial:
                return "\(durationText(for: offer.period)) free if eligible"
            case .payAsYouGo, .payUpFront:
                return "Intro offer if eligible"
            case .unknown:
                return nil
            }
        case .ineligible:
            return nil
        }
    }

    func billingDisclosureText(for plan: PricingPlan) -> String {
        let recurringPrice = periodText(for: plan)
        guard let offer = eligibleIntroOffer(for: plan) else {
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

    private func product(for plan: PricingPlan) -> SubscriptionProductInfo? {
        switch plan {
        case .yearly:
            return yearlyProduct
        case .monthly:
            return monthlyProduct
        }
    }

    private func configuredIntroOffer(for plan: PricingPlan) -> SubscriptionIntroOfferInfo? {
        product(for: plan)?.introOffer
    }

    private func eligibleIntroOffer(for plan: PricingPlan) -> SubscriptionIntroOfferInfo? {
        guard let product = product(for: plan),
              let introOffer = product.introOffer,
              introEligibilityByProductID[product.id] == .eligible else {
            return nil
        }

        return introOffer
    }

    private func introEligibility(for plan: PricingPlan) -> SubscriptionIntroEligibility {
        guard let product = product(for: plan) else { return .unknown }
        return introEligibilityByProductID[product.id] ?? .unknown
    }

    private func trialDurationText(for plan: PricingPlan) -> String? {
        guard let offer = eligibleIntroOffer(for: plan),
              offer.paymentMode == .freeTrial else {
            return nil
        }

        return durationText(for: offer.period)
    }

    private func legalIntroOfferSummary(for plan: PricingPlan, recurringPriceText: String) -> String? {
        guard let offer = configuredIntroOffer(for: plan) else { return nil }

        let planName = plan == .yearly ? "annual" : "monthly"
        switch offer.paymentMode {
        case .freeTrial:
            return "Eligible subscribers can start the \(planName) plan with \(durationText(for: offer.period)) free, then \(recurringPriceText)."
        case .payAsYouGo, .payUpFront:
            return "The \(planName) plan may include an introductory offer before renewing at \(recurringPriceText)."
        case .unknown:
            return nil
        }
    }

    private func hyphenatedDurationText(_ duration: String) -> String {
        if duration.hasSuffix(" days") {
            return duration.replacingOccurrences(of: " days", with: "-day")
        }
        if duration.hasSuffix(" months") {
            return duration.replacingOccurrences(of: " months", with: "-month")
        }
        if duration.hasSuffix(" years") {
            return duration.replacingOccurrences(of: " years", with: "-year")
        }
        if duration.hasSuffix(" weeks") {
            return duration.replacingOccurrences(of: " weeks", with: "-week")
        }
        if duration.hasSuffix(" day") || duration.hasSuffix(" month") || duration.hasSuffix(" year") || duration.hasSuffix(" week") {
            return duration.replacingOccurrences(of: " ", with: "-")
        }
        return duration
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
}
