import SwiftUI
import StoreKit
import Observation

// Use explicit StoreKit.Product to avoid ambiguity
typealias SKProduct = StoreKit.Product

// MARK: - Product IDs (outside class to avoid actor isolation issues)

enum PaywallProductIds {
    static let yearly = "com.davidpukha.TunnelVision.premium.annual"
    static let monthly = "com.davidpukha.TunnelVision.premium.monthly"
    /// Yearly product with introductory offer - used ONLY in GiftCardOfferSheet
    static let yearlyIntro = "com.davidpukha.TunnelVision.premium.annual.intro"
}

// MARK: - Pricing Fallback Text

enum PaywallPricingFallback {
    static let unavailable = "--"
    static let loadErrorMessage = "Unable to load App Store prices. Please try again."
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
    
    /// Real StoreKit products loaded from App Store Connect
    private(set) var yearlyProduct: SKProduct?
    private(set) var monthlyProduct: SKProduct?
    
    private let subscriptionManager: SubscriptionManagerProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let analyticsService: AnalyticsServiceProtocol?
    private var paywallContext: String = "unknown"
    
    // MARK: - Computed Properties
    
    /// Check if user already has premium via Superwall
    var isPremium: Bool {
        subscriptionStatusProvider.isActive
    }
    
    /// Check if products are loaded
    var productsLoaded: Bool {
        yearlyProduct != nil || monthlyProduct != nil
    }
    
    /// Check if current plan can be purchased
    var canPurchaseSelectedPlan: Bool {
        !hasActiveSubscription && selectedProduct != nil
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
        // Don't auto-load products - wait until paywall is shown
        // This prevents Apple ID sign-in prompt on app launch
    }

    func trackPaywallViewed(context: String) {
        paywallContext = context
        analyticsService?.logEvent("paywall_viewed", parameters: eventProperties())
    }

    func trackPaywallClosed() {
        analyticsService?.logEvent("paywall_closed", parameters: eventProperties())
    }
    
    /// Call this when the paywall view appears
    func loadProductsIfNeeded() {
        guard !productsLoaded && !isLoading else { return }
        Task {
            _ = await refreshActiveSubscriptionStatus()
            await loadProducts()
        }
    }
    
    // MARK: - Product Loading
    
    /// Load products from App Store Connect using StoreKit 2
    func loadProducts() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let productIds = [PaywallProductIds.yearly, PaywallProductIds.monthly]
            let products = try await SKProduct.products(for: productIds)
            
            for product in products {
                switch product.id {
                case PaywallProductIds.yearly:
                    yearlyProduct = product
                case PaywallProductIds.monthly:
                    monthlyProduct = product
                default:
                    break
                }
            }
            
            // Keep selection valid if only one product is available.
            if selectedProduct == nil, monthlyProduct != nil {
                selectedPlan = .monthly
            }
            
            #if DEBUG
            if let storefront = await Storefront.current {
                print("[PaywallVM] Storefront: \(storefront.countryCode)")
            }
            print("[PaywallVM] Loaded \(products.count) products:")
            products.forEach { print("  - \($0.id): \($0.displayPrice)") }
            #endif
            
            if yearlyProduct == nil && monthlyProduct == nil {
                errorMessage = PaywallPricingFallback.loadErrorMessage
            }
        } catch {
            #if DEBUG
            print("[PaywallVM] Failed to load products: \(error)")
            #endif
            errorMessage = PaywallPricingFallback.loadErrorMessage
        }
        
        isLoading = false
    }
    
    // MARK: - Purchase
    
    /// Purchase the currently selected plan
    func purchase() async {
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
            let result = try await product.purchase()
            
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    // Purchase verified - finish the transaction
                    await transaction.finish()
                    purchaseSuccess = true
                    
                    // Update Superwall subscription status
                    await updateSuperwallStatus()
                    analyticsService?.logEvent("paywall_purchase_succeeded", parameters: eventProperties(product: product))
                    analyticsService?.logEvent("subscription_activated", parameters: eventProperties(product: product))
                    if product.subscription?.introductoryOffer != nil {
                        analyticsService?.logEvent("trial_started", parameters: eventProperties(product: product))
                    }
                    
                    #if DEBUG
                    print("[PaywallVM] Purchase successful: \(product.id)")
                    #endif
                    
                case .unverified(_, let error):
                    errorMessage = "Purchase verification failed: \(error.localizedDescription)"
                    analyticsService?.logEvent(
                        "paywall_purchase_unverified",
                        parameters: eventProperties(product: product, extra: ["error": error.localizedDescription])
                    )
                    #if DEBUG
                    print("[PaywallVM] Purchase unverified: \(error)")
                    #endif
                }
                
            case .userCancelled:
                analyticsService?.logEvent("paywall_purchase_cancelled", parameters: eventProperties(product: product))
                #if DEBUG
                print("[PaywallVM] User cancelled purchase")
                #endif
                
            case .pending:
                errorMessage = "Purchase is pending approval"
                analyticsService?.logEvent("paywall_purchase_pending", parameters: eventProperties(product: product))
                #if DEBUG
                print("[PaywallVM] Purchase pending")
                #endif
                
            @unknown default:
                errorMessage = "Unknown purchase result"
                analyticsService?.logEvent("paywall_purchase_unknown_result", parameters: eventProperties(product: product))
            }
        } catch {
            errorMessage = "Purchase failed: \(error.localizedDescription)"
            analyticsService?.logEvent(
                "paywall_purchase_failed",
                parameters: eventProperties(product: product, extra: ["error": error.localizedDescription])
            )
            #if DEBUG
            print("[PaywallVM] Purchase error: \(error)")
            #endif
        }
        
        isPurchasing = false
    }
    
    /// Convenience wrapper for button action
    func continueAction() {
        Task {
            await purchase()
        }
    }
    
    // MARK: - Restore Purchases
    
    func restorePurchases() {
        Task {
            await restore()
        }
    }
    
    private func restore() async {
        isLoading = true
        errorMessage = nil
        analyticsService?.logEvent("paywall_restore_started", parameters: eventProperties())
        
        do {
            try await AppStore.sync()
            let restored = await refreshActiveSubscriptionStatus()
            if restored {
                purchaseSuccess = true
                await updateSuperwallStatus()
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
            print("[PaywallVM] Restore error: \(error)")
            #endif
        }
        
        isLoading = false
    }
    
    // MARK: - Superwall Integration
    
    /// Update Superwall's subscription status after purchase
    private func updateSuperwallStatus() async {
        let hasActiveEntitlement = await refreshActiveSubscriptionStatus()
        
        // Sync premium status to database so other users can see the PRO badge
        await subscriptionManager.syncPremiumStatusToDatabase()
        
        #if DEBUG
        print("[PaywallVM] Updated Superwall status. Active: \(hasActiveEntitlement)")
        #endif
    }
    
    // MARK: - Helpers
    
    /// Get the StoreKit product for the selected plan
    private var selectedProduct: SKProduct? {
        switch selectedPlan {
        case .yearly:
            return yearlyProduct
        case .monthly:
            return monthlyProduct
        }
    }
    
    func selectPlan(_ plan: PricingPlan) {
        guard selectedPlan != plan else { return }
        selectedPlan = plan
        analyticsService?.logEvent("paywall_plan_selected", parameters: eventProperties())
    }
    
    /// Check current entitlements to determine active subscription status
    @discardableResult
    private func refreshActiveSubscriptionStatus() async -> Bool {
        let eligibleProductIDs: Set<String> = [
            PaywallProductIds.yearly,
            PaywallProductIds.monthly,
            PaywallProductIds.yearlyIntro
        ]
        
        var hasActiveEntitlement = false
        
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            guard eligibleProductIDs.contains(transaction.productID) else { continue }
            
            #if DEBUG
            print("[PaywallVM] Active entitlement: \(transaction.productID)")
            if #available(iOS 17.0, *) {
                print("[PaywallVM] Entitlement storefront: \(transaction.storefront.countryCode)")
            }
            if #available(iOS 16.0, *) {
                let currencyCode = transaction.currency?.identifier ?? "unknown"
                print("[PaywallVM] Entitlement currency: \(currencyCode)")
            }
            #endif
            
            hasActiveEntitlement = true
            break
        }
        
        hasActiveSubscription = hasActiveEntitlement
        
        if hasActiveEntitlement {
            subscriptionStatusProvider.setActive(entitlementId: "premium")
        } else {
            subscriptionStatusProvider.setInactive()
        }
        
        return hasActiveEntitlement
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
    func eventProperties(product: SKProduct? = nil, extra: [String: Any]? = nil) -> [String: Any] {
        var properties: [String: Any] = [
            "context": paywallContext,
            "selected_plan": selectedPlan.title.lowercased(),
            "selected_plan_product_id": selectedPlan.productId
        ]

        if let product {
            properties["product_id"] = product.id
            properties["price"] = NSDecimalNumber(decimal: product.price).doubleValue
            properties["currency"] = product.priceFormatStyle.currencyCode
            properties["display_price"] = product.displayPrice
            properties["has_intro_offer"] = product.subscription?.introductoryOffer != nil
        }

        extra?.forEach { key, value in
            properties[key] = value
        }

        return properties
    }
}

// MARK: - Pricing Display (with Placeholders)

extension PaywallViewModel {
    
    /// Get display price for a plan (real or placeholder) - just the price, no period
    func displayPrice(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            return yearlyProduct?.displayPrice ?? PaywallPricingFallback.unavailable
        case .monthly:
            return monthlyProduct?.displayPrice ?? PaywallPricingFallback.unavailable
        }
    }
    
    /// Get price per month (real or placeholder) - just the price, no "/month"
    func pricePerMonth(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            if let product = yearlyProduct {
                let monthly = product.price / 12
                return formatPrice(monthly, using: product.priceFormatStyle)
            }
            return PaywallPricingFallback.unavailable
        case .monthly:
            return monthlyProduct?.displayPrice ?? PaywallPricingFallback.unavailable
        }
    }
    
    /// Get price per day for the selected plan
    func pricePerDay(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            if let product = yearlyProduct {
                let daily = product.price / 365
                return formatPrice(daily, using: product.priceFormatStyle)
            }
            return PaywallPricingFallback.unavailable
        case .monthly:
            if let product = monthlyProduct {
                let daily = product.price / 30
                return formatPrice(daily, using: product.priceFormatStyle)
            }
            return PaywallPricingFallback.unavailable
        }
    }
    
    /// Format price header text: "X/day (Y/year)" or "X/day (Y/month)"
    func priceHeaderText(for plan: PricingPlan) -> String {
        let perDay = pricePerDay(for: plan)
        let total = displayPrice(for: plan)
        let period = plan == .yearly ? "year" : "month"
        return "\(perDay)/day (\(total)/\(period))"
    }
    
    /// Get subscription period text (price + period suffix)
    func periodText(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            if let product = yearlyProduct {
                return "\(product.displayPrice)/year"
            }
            return "\(PaywallPricingFallback.unavailable)/year"
        case .monthly:
            if let product = monthlyProduct {
                return "\(product.displayPrice)/month"
            }
            return "\(PaywallPricingFallback.unavailable)/month"
        }
    }

    func hasFreeTrial(for plan: PricingPlan) -> Bool {
        guard let offer = product(for: plan)?.subscription?.introductoryOffer else { return false }
        return offer.paymentMode == .freeTrial
    }

    func trialLabel(for plan: PricingPlan) -> String? {
        guard let offer = product(for: plan)?.subscription?.introductoryOffer else { return nil }

        switch offer.paymentMode {
        case .freeTrial:
            return "\(durationText(for: offer.period)) free"
        case .payAsYouGo, .payUpFront:
            return "Intro: \(offer.displayPrice)"
        default:
            return "Intro offer"
        }
    }

    func billingDisclosureText(for plan: PricingPlan) -> String {
        let recurringPrice = periodText(for: plan)
        guard let offer = product(for: plan)?.subscription?.introductoryOffer else {
            return "Subscription auto-renews at \(recurringPrice) unless canceled at least 24 hours before the end of the current period."
        }

        switch offer.paymentMode {
        case .freeTrial:
            let trialDuration = durationText(for: offer.period)
            return "Free for \(trialDuration), then \(recurringPrice). Subscription auto-renews unless canceled at least 24 hours before the end of the trial."
        case .payAsYouGo, .payUpFront:
            return "Introductory offer applies first, then \(recurringPrice). Subscription auto-renews unless canceled at least 24 hours before the end of the current period."
        default:
            return "Subscription auto-renews at \(recurringPrice) unless canceled at least 24 hours before the end of the current period."
        }
    }
    
    /// Helper to format decimal price with locale (matches StoreKit's displayPrice format)
    private func formatPrice(_ amount: Decimal, using style: Decimal.FormatStyle.Currency) -> String {
        amount.formatted(style)
    }

    private func product(for plan: PricingPlan) -> SKProduct? {
        switch plan {
        case .yearly:
            return yearlyProduct
        case .monthly:
            return monthlyProduct
        }
    }

    private func durationText(for period: Product.SubscriptionPeriod) -> String {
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
