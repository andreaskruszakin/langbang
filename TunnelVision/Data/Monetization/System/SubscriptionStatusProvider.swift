import Foundation
import RevenueCat
import StoreKit

@MainActor
final class RevenueCatSubscriptionStatusProvider: SubscriptionStatusProviding {
    private var activeEntitlementID: String?

    var isActive: Bool {
        activeEntitlementID != nil
    }

    func setActive(entitlementId: String) {
        activeEntitlementID = entitlementId
    }

    func setInactive() {
        activeEntitlementID = nil
    }
}

@MainActor
final class RevenueCatSubscriptionStorefront: SubscriptionStorefrontProtocol {
    private let subscriptionStatusProvider: SubscriptionStatusProviding

    init(subscriptionStatusProvider: SubscriptionStatusProviding) {
        self.subscriptionStatusProvider = subscriptionStatusProvider
    }

    func currentOffering() async throws -> SubscriptionOfferingInfo? {
        let offerings = try await Purchases.shared.offerings()
        guard let offering = offerings.current ?? offerings.all.values.first else {
            return nil
        }

        let yearly =
            offering.annual
            ?? offering.package(identifier: RevenueCatPackageIds.yearly)
            ?? offering.availablePackages.first(where: {
                $0.storeProduct.productIdentifier == PaywallProductIds.yearly
                    || $0.storeProduct.productIdentifier == PaywallProductIds.yearlyIntro
            })
        let monthly =
            offering.monthly
            ?? offering.package(identifier: RevenueCatPackageIds.monthly)
            ?? offering.availablePackages.first(where: { $0.storeProduct.productIdentifier == PaywallProductIds.monthly })

        return SubscriptionOfferingInfo(
            identifier: offering.identifier,
            yearlyProduct: yearly.map { mapProduct($0.storeProduct) },
            monthlyProduct: monthly.map { mapProduct($0.storeProduct) }
        )
    }

    func fetchProducts(ids: [String]) async -> [SubscriptionProductInfo] {
        let products = await Purchases.shared.products(ids)
        return products.map(mapProduct)
    }

    func purchase(productID: String) async throws -> SubscriptionPurchaseResult {
        let products = await Purchases.shared.products([productID])
        guard let product = products.first(where: { $0.productIdentifier == productID }) else {
            throw DomainError.backend("Unable to load product \(productID)")
        }

        let (_, customerInfo, userCancelled) = try await Purchases.shared.purchase(product: product)
        let state = mapCustomerState(customerInfo)
        apply(customerState: state)
        return SubscriptionPurchaseResult(customerState: state, userCancelled: userCancelled)
    }

    func restorePurchases() async throws -> SubscriptionCustomerState {
        let customerInfo = try await Purchases.shared.restorePurchases()
        let state = mapCustomerState(customerInfo)
        apply(customerState: state)
        return state
    }

    func refreshCustomerState() async throws -> SubscriptionCustomerState {
        let customerInfo = try await Purchases.shared.customerInfo(fetchPolicy: .fetchCurrent)
        let state = mapCustomerState(customerInfo)
        apply(customerState: state)
        return state
    }

    func introEligibility(for productID: String) async -> SubscriptionIntroEligibility {
        do {
            let products = try await Product.products(for: [productID])
            guard let product = products.first,
                  let subscription = product.subscription else {
                return .unknown
            }

            let eligible = await subscription.isEligibleForIntroOffer
            return eligible ? .eligible : .ineligible
        } catch {
            return .unknown
        }
    }

    func setAttributionAttributes(_ attributes: [String: String]) {
        Purchases.shared.attribution.setAttributes(attributes)
    }

    private func apply(customerState: SubscriptionCustomerState) {
        if let entitlementID = customerState.activeEntitlementID {
            subscriptionStatusProvider.setActive(entitlementId: entitlementID)
        } else {
            subscriptionStatusProvider.setInactive()
        }
    }

    private func mapProduct(_ product: StoreProduct) -> SubscriptionProductInfo {
        SubscriptionProductInfo(
            id: product.productIdentifier,
            price: product.price,
            localizedPrice: product.localizedPriceString,
            currencyCode: product.currencyCode,
            introOffer: product.introductoryDiscount.map(mapIntroOffer)
        )
    }

    private func mapIntroOffer(_ offer: StoreProductDiscount) -> SubscriptionIntroOfferInfo {
        SubscriptionIntroOfferInfo(
            price: offer.price,
            localizedPrice: offer.localizedPriceString,
            paymentMode: mapPaymentMode(offer.paymentMode),
            period: mapPeriod(offer.subscriptionPeriod)
        )
    }

    private func mapPaymentMode(_ paymentMode: StoreProductDiscount.PaymentMode) -> SubscriptionOfferPaymentMode {
        switch paymentMode {
        case .freeTrial:
            return .freeTrial
        case .payAsYouGo:
            return .payAsYouGo
        case .payUpFront:
            return .payUpFront
        @unknown default:
            return .unknown
        }
    }

    private func mapPeriod(_ period: RevenueCat.SubscriptionPeriod) -> SubscriptionPeriodInfo {
        let unit: SubscriptionPeriodInfo.Unit
        switch period.unit {
        case .day:
            unit = .day
        case .week:
            unit = .week
        case .month:
            unit = .month
        case .year:
            unit = .year
        @unknown default:
            unit = .unknown
        }

        return SubscriptionPeriodInfo(unit: unit, value: period.value)
    }

    private func mapCustomerState(_ customerInfo: CustomerInfo) -> SubscriptionCustomerState {
        let activeEntitlementID = RevenueCatEntitlementResolver.activeEntitlementID(in: customerInfo)
        let expirationDate = activeEntitlementID.flatMap { customerInfo.expirationDate(forEntitlement: $0) }

        return SubscriptionCustomerState(
            activeEntitlementID: activeEntitlementID,
            activeProductIDs: Set(customerInfo.activeSubscriptions),
            expirationDate: expirationDate
        )
    }
}
