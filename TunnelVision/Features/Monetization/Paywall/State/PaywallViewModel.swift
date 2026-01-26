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

// MARK: - Placeholder Prices (shown before products load)

enum PaywallPlaceholderPrices {
    static let yearly = "€99.99"
    static let monthly = "€17.99"
    static let yearlyPerMonth = "€8.33"
    static let yearlyPerDay = "€0.27"
    static let monthlyPerDay = "€0.60"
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
    
    /// Real StoreKit products loaded from App Store Connect
    private(set) var yearlyProduct: SKProduct?
    private(set) var monthlyProduct: SKProduct?
    
    private let subscriptionManager: SubscriptionManager
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    
    // MARK: - Computed Properties
    
    /// Check if user already has premium via Superwall
    var isPremium: Bool {
        subscriptionStatusProvider.isActive
    }
    
    /// Check if products are loaded
    var productsLoaded: Bool {
        yearlyProduct != nil || monthlyProduct != nil
    }
    
    // MARK: - Init
    
    init(
        subscriptionManager: SubscriptionManager,
        subscriptionStatusProvider: SubscriptionStatusProviding
    ) {
        self.subscriptionManager = subscriptionManager
        self.subscriptionStatusProvider = subscriptionStatusProvider
        // Don't auto-load products - wait until paywall is shown
        // This prevents Apple ID sign-in prompt on app launch
    }
    
    /// Call this when the paywall view appears
    func loadProductsIfNeeded() {
        guard !productsLoaded && !isLoading else { return }
        Task {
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
            
            #if DEBUG
            print("[PaywallVM] Loaded \(products.count) products:")
            products.forEach { print("  - \($0.id): \($0.displayPrice)") }
            #endif
            
            // Don't show error - just use placeholders if no products
        } catch {
            #if DEBUG
            print("[PaywallVM] Failed to load products: \(error)")
            #endif
            // Don't show error to user - just use placeholders
        }
        
        isLoading = false
    }
    
    // MARK: - Purchase
    
    /// Purchase the currently selected plan
    func purchase() async {
        guard let product = selectedProduct else {
            // No real product loaded - show helpful message
            errorMessage = "Products are loading. Please try again."
            return
        }
        
        isPurchasing = true
        errorMessage = nil
        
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
                    
                    #if DEBUG
                    print("[PaywallVM] Purchase successful: \(product.id)")
                    #endif
                    
                case .unverified(_, let error):
                    errorMessage = "Purchase verification failed: \(error.localizedDescription)"
                    #if DEBUG
                    print("[PaywallVM] Purchase unverified: \(error)")
                    #endif
                }
                
            case .userCancelled:
                #if DEBUG
                print("[PaywallVM] User cancelled purchase")
                #endif
                
            case .pending:
                errorMessage = "Purchase is pending approval"
                #if DEBUG
                print("[PaywallVM] Purchase pending")
                #endif
                
            @unknown default:
                errorMessage = "Unknown purchase result"
            }
        } catch {
            errorMessage = "Purchase failed: \(error.localizedDescription)"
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
        
        do {
            try await AppStore.sync()
            
            // Check current entitlements after sync
            for await result in Transaction.currentEntitlements {
                if case .verified(let transaction) = result {
                    #if DEBUG
                    print("[PaywallVM] Found entitlement: \(transaction.productID)")
                    #endif
                    
                    if transaction.productID == PaywallProductIds.yearly ||
                       transaction.productID == PaywallProductIds.monthly ||
                       transaction.productID == PaywallProductIds.yearlyIntro {
                        purchaseSuccess = true
                        await updateSuperwallStatus()
                        break
                    }
                }
            }
            
            if !purchaseSuccess {
                errorMessage = "No purchases to restore"
            }
        } catch {
            errorMessage = "Restore failed: \(error.localizedDescription)"
            #if DEBUG
            print("[PaywallVM] Restore error: \(error)")
            #endif
        }
        
        isLoading = false
    }
    
    // MARK: - Superwall Integration
    
    /// Update Superwall's subscription status after purchase
    private func updateSuperwallStatus() async {
        // Superwall automatically syncs with StoreKit when using default purchase handling
        // If you need manual control, create entitlements and set the status:
        subscriptionStatusProvider.setActive(entitlementId: "premium")
        
        // Sync premium status to database so other users can see the PRO badge
        await subscriptionManager.syncPremiumStatusToDatabase()
        
        #if DEBUG
        print("[PaywallVM] Updated Superwall status to active")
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
        selectedPlan = plan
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
        
        var trialText: String {
            return "7 days free"
        }
    }
}

// MARK: - Pricing Display (with Placeholders)

extension PaywallViewModel {
    
    /// Get display price for a plan (real or placeholder) - just the price, no period
    func displayPrice(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            return yearlyProduct?.displayPrice ?? PaywallPlaceholderPrices.yearly
        case .monthly:
            return monthlyProduct?.displayPrice ?? PaywallPlaceholderPrices.monthly
        }
    }
    
    /// Get price per month (real or placeholder) - just the price, no "/month"
    func pricePerMonth(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            if let product = yearlyProduct {
                let monthly = product.price / 12
                return formatPrice(monthly, locale: product.priceFormatStyle.locale)
            }
            return PaywallPlaceholderPrices.yearlyPerMonth
        case .monthly:
            return monthlyProduct?.displayPrice ?? PaywallPlaceholderPrices.monthly
        }
    }
    
    /// Get price per day for the selected plan
    func pricePerDay(for plan: PricingPlan) -> String {
        switch plan {
        case .yearly:
            if let product = yearlyProduct {
                let daily = product.price / 365
                return formatPrice(daily, locale: product.priceFormatStyle.locale)
            }
            return PaywallPlaceholderPrices.yearlyPerDay
        case .monthly:
            if let product = monthlyProduct {
                let daily = product.price / 30
                return formatPrice(daily, locale: product.priceFormatStyle.locale)
            }
            return PaywallPlaceholderPrices.monthlyPerDay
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
            return "\(PaywallPlaceholderPrices.yearly)/year"
        case .monthly:
            if let product = monthlyProduct {
                return "\(product.displayPrice)/month"
            }
            return "\(PaywallPlaceholderPrices.monthly)/month"
        }
    }
    
    /// Helper to format decimal price with locale (matches StoreKit's displayPrice format)
    private func formatPrice(_ amount: Decimal, locale: Locale) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = locale
        // Use the locale's native currency symbol (€) to match StoreKit's displayPrice
        return formatter.string(from: amount as NSDecimalNumber) ?? "--"
    }
}
