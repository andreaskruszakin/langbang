import SwiftUI
import Observation
import RevenueCat

typealias RCPackage = RevenueCat.Package
typealias RCStoreProduct = RevenueCat.StoreProduct

// MARK: - Product IDs

enum PaywallProductIds {
    static let yearly = "com.davidpukha.TunnelVision.premium.annual"
    static let monthly = "com.davidpukha.TunnelVision.premium.monthly"
    /// Yearly product with introductory offer - used ONLY in GiftCardOfferSheet
    static let yearlyIntro = "com.davidpukha.TunnelVision.premium.annual.intro"
}

enum RevenueCatPackageIds {
    static let yearly = "yearly"
    static let monthly = "monthly"
}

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

    private(set) var yearlyPackage: RCPackage?
    private(set) var monthlyPackage: RCPackage?
    private(set) var currentOffering: Offering?

    private let subscriptionManager: SubscriptionManagerProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let analyticsService: AnalyticsServiceProtocol?
    private var paywallContext: String = "unknown"

    // MARK: - Computed Properties

    var isPremium: Bool {
        subscriptionStatusProvider.isActive
    }

    var productsLoaded: Bool {
        yearlyPackage != nil || monthlyPackage != nil
    }

    var canPurchaseSelectedPlan: Bool {
        !hasActiveSubscription && selectedPackage != nil
    }

    // MARK: - Init

    init(
        subscriptionManager: SubscriptionManagerProtocol,
        subscriptionStatusProvider: SubscriptionStatusProviding,
        analyticsService: AnalyticsServiceProtocol?
    ) {
        self.subscriptionManager = subscriptionManager
        self.subscriptionStatusProvider = subscriptionStatusProvider
        self.analyticsService = analyticsService
    }

    func trackPaywallViewed(context: String) {
        paywallContext = context
        analyticsService?.logEvent("paywall_viewed", parameters: eventProperties())
    }

    func trackPaywallClosed() {
        analyticsService?.logEvent("paywall_closed", parameters: eventProperties())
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
            let offerings = try await Purchases.shared.offerings()
            let offering = offerings.current ?? offerings.all.values.first

            guard let offering else {
                yearlyPackage = nil
                monthlyPackage = nil
                errorMessage = PaywallPricingFallback.loadErrorMessage
                isLoading = false
                return
            }

            currentOffering = offering
            resolvePackages(from: offering)

            if selectedPackage == nil, monthlyPackage != nil {
                selectedPlan = .monthly
            }

            #if DEBUG
            print("[PaywallVM] Offering: \(offering.identifier)")
            print("[PaywallVM] Available packages: \(offering.availablePackages.map(\.identifier))")
            #endif

            if yearlyPackage == nil && monthlyPackage == nil {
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
        if hasActiveSubscription || isPremium {
            errorMessage = "You already have an active subscription."
            return
        }

        guard let package = selectedPackage else {
            errorMessage = PaywallPricingFallback.loadErrorMessage
            return
        }

        let product = package.storeProduct
        isPurchasing = true
        errorMessage = nil
        analyticsService?.logEvent("paywall_purchase_started", parameters: eventProperties(product: product))

        do {
            let (_, customerInfo, userCancelled) = try await Purchases.shared.purchase(package: package)

            if userCancelled {
                analyticsService?.logEvent("paywall_purchase_cancelled", parameters: eventProperties(product: product))
                isPurchasing = false
                return
            }

            purchaseSuccess = true
            let hasActiveEntitlement = applyCustomerInfo(customerInfo)

            if hasActiveEntitlement {
                await syncPremiumStatusToDatabase()
            }

            analyticsService?.logEvent("paywall_purchase_succeeded", parameters: eventProperties(product: product))
            analyticsService?.logEvent("subscription_activated", parameters: eventProperties(product: product))

            if product.introductoryDiscount?.paymentMode == .freeTrial {
                analyticsService?.logEvent("trial_started", parameters: eventProperties(product: product))
            }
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
        isLoading = true
        errorMessage = nil
        analyticsService?.logEvent("paywall_restore_started", parameters: eventProperties())

        do {
            let customerInfo = try await Purchases.shared.restorePurchases()
            let restored = applyCustomerInfo(customerInfo)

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
            let customerInfo = try await Purchases.shared.customerInfo(fetchPolicy: .fetchCurrent)
            return applyCustomerInfo(customerInfo)
        } catch {
            #if DEBUG
            print("[PaywallVM] Failed to refresh customer info: \(error.localizedDescription)")
            #endif
            return isPremium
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

    private func syncPremiumStatusToDatabase() async {
        await subscriptionManager.syncPremiumStatusToDatabase()
    }

    private func resolvePackages(from offering: Offering) {
        yearlyPackage =
            offering.annual
            ?? offering.package(identifier: RevenueCatPackageIds.yearly)
            ?? offering.availablePackages.first(where: { $0.storeProduct.productIdentifier == PaywallProductIds.yearly })

        monthlyPackage =
            offering.monthly
            ?? offering.package(identifier: RevenueCatPackageIds.monthly)
            ?? offering.availablePackages.first(where: { $0.storeProduct.productIdentifier == PaywallProductIds.monthly })
    }

    private var selectedPackage: RCPackage? {
        switch selectedPlan {
        case .yearly:
            return yearlyPackage
        case .monthly:
            return monthlyPackage
        }
    }

    private var selectedProduct: RCStoreProduct? {
        selectedPackage?.storeProduct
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
    func eventProperties(product: RCStoreProduct? = nil, extra: [String: Any]? = nil) -> [String: Any] {
        var properties: [String: Any] = [
            "context": paywallContext,
            "selected_plan": selectedPlan.title.lowercased(),
            "selected_plan_product_id": selectedPlan.productId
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

// MARK: - Pricing Display (with Placeholders)

extension PaywallViewModel {

    func displayPrice(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            return yearlyPackage?.storeProduct.localizedPriceString ?? PaywallPricingFallback.unavailable
        case .monthly:
            return monthlyPackage?.storeProduct.localizedPriceString ?? PaywallPricingFallback.unavailable
        }
    }

    func pricePerMonth(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            if let product = yearlyPackage?.storeProduct {
                let monthly = product.price / 12
                return formatPrice(monthly, using: product.priceFormatter)
            }
            return PaywallPricingFallback.unavailable
        case .monthly:
            return monthlyPackage?.storeProduct.localizedPriceString ?? PaywallPricingFallback.unavailable
        }
    }

    func pricePerDay(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            if let product = yearlyPackage?.storeProduct {
                let daily = product.price / 365
                return formatPrice(daily, using: product.priceFormatter)
            }
            return PaywallPricingFallback.unavailable
        case .monthly:
            if let product = monthlyPackage?.storeProduct {
                let daily = product.price / 30
                return formatPrice(daily, using: product.priceFormatter)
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
            if let product = yearlyPackage?.storeProduct {
                return "\(product.localizedPriceString)/year"
            }
            return "\(PaywallPricingFallback.unavailable)/year"
        case .monthly:
            if let product = monthlyPackage?.storeProduct {
                return "\(product.localizedPriceString)/month"
            }
            return "\(PaywallPricingFallback.unavailable)/month"
        }
    }

    func hasFreeTrial(for plan: PricingPlan) -> Bool {
        guard let offer = product(for: plan)?.introductoryDiscount else { return false }
        return offer.paymentMode == .freeTrial
    }

    func trialLabel(for plan: PricingPlan) -> String? {
        guard let offer = product(for: plan)?.introductoryDiscount else { return nil }

        switch offer.paymentMode {
        case .freeTrial:
            return "\(durationText(for: offer.subscriptionPeriod)) free"
        case .payAsYouGo, .payUpFront:
            return "Intro: \(offer.localizedPriceString)"
        @unknown default:
            return "Intro offer"
        }
    }

    func billingDisclosureText(for plan: PricingPlan) -> String {
        let recurringPrice = periodText(for: plan)
        guard let offer = product(for: plan)?.introductoryDiscount else {
            return "Subscription auto-renews at \(recurringPrice) unless canceled at least 24 hours before the end of the current period."
        }

        switch offer.paymentMode {
        case .freeTrial:
            let trialDuration = durationText(for: offer.subscriptionPeriod)
            return "Free for \(trialDuration), then \(recurringPrice). Subscription auto-renews unless canceled at least 24 hours before the end of the trial."
        case .payAsYouGo, .payUpFront:
            return "Introductory offer applies first, then \(recurringPrice). Subscription auto-renews unless canceled at least 24 hours before the end of the current period."
        @unknown default:
            return "Subscription auto-renews at \(recurringPrice) unless canceled at least 24 hours before the end of the current period."
        }
    }

    private func formatPrice(_ amount: Decimal, using formatter: NumberFormatter?) -> String {
        guard let formatter else {
            return NSDecimalNumber(decimal: amount).stringValue
        }

        return formatter.string(from: amount as NSDecimalNumber) ?? NSDecimalNumber(decimal: amount).stringValue
    }

    private func product(for plan: PricingPlan) -> RCStoreProduct? {
        switch plan {
        case .yearly:
            return yearlyPackage?.storeProduct
        case .monthly:
            return monthlyPackage?.storeProduct
        }
    }

    private func durationText(for period: SubscriptionPeriod) -> String {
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
        @unknown default:
            unit = "period"
        }

        return "\(period.value) \(unit)"
    }
}

