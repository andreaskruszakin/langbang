import Foundation

enum PaywallProductIds {
    static let yearly = "com.davidpukha.TunnelVision.premium.annual"
    static let monthly = "com.davidpukha.TunnelVision.premium.monthly"
    static let yearlyIntro = "com.davidpukha.TunnelVision.premium.annual.intro"
}

enum RevenueCatPackageIds {
    static let yearly = "yearly"
    static let monthly = "monthly"
}

@MainActor
protocol SubscriptionManagerProtocol: AnyObject {
    var isPremium: Bool { get }
    func canCreateHabit(currentCount: Int) -> Bool
    func canCreateVision(currentCount: Int) -> Bool
    var canUseScheduleAppBlocking: Bool { get }
    func fetchHabitCount() async -> Int
    func fetchVisionCount() async -> Int
    func syncPremiumStatusToDatabase() async
}

public enum SubscriptionOfferPaymentMode: String, Equatable, Sendable {
    case freeTrial
    case payAsYouGo
    case payUpFront
    case unknown
}

public struct SubscriptionPeriodInfo: Equatable, Sendable {
    public enum Unit: Equatable, Sendable {
        case day
        case week
        case month
        case year
        case unknown
    }

    public let unit: Unit
    public let value: Int

    public init(unit: Unit, value: Int) {
        self.unit = unit
        self.value = value
    }
}

public struct SubscriptionIntroOfferInfo: Equatable, Sendable {
    public let price: Decimal
    public let localizedPrice: String
    public let paymentMode: SubscriptionOfferPaymentMode
    public let period: SubscriptionPeriodInfo

    public init(
        price: Decimal,
        localizedPrice: String,
        paymentMode: SubscriptionOfferPaymentMode,
        period: SubscriptionPeriodInfo
    ) {
        self.price = price
        self.localizedPrice = localizedPrice
        self.paymentMode = paymentMode
        self.period = period
    }
}

public struct SubscriptionProductInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let price: Decimal
    public let localizedPrice: String
    public let currencyCode: String?
    public let introOffer: SubscriptionIntroOfferInfo?

    public init(
        id: String,
        price: Decimal,
        localizedPrice: String,
        currencyCode: String?,
        introOffer: SubscriptionIntroOfferInfo?
    ) {
        self.id = id
        self.price = price
        self.localizedPrice = localizedPrice
        self.currencyCode = currencyCode
        self.introOffer = introOffer
    }
}

public struct SubscriptionOfferingInfo: Equatable, Sendable {
    public let identifier: String
    public let yearlyProduct: SubscriptionProductInfo?
    public let monthlyProduct: SubscriptionProductInfo?

    public init(
        identifier: String,
        yearlyProduct: SubscriptionProductInfo?,
        monthlyProduct: SubscriptionProductInfo?
    ) {
        self.identifier = identifier
        self.yearlyProduct = yearlyProduct
        self.monthlyProduct = monthlyProduct
    }
}

public struct SubscriptionCustomerState: Equatable, Sendable {
    public let activeEntitlementID: String?
    public let activeProductIDs: Set<String>
    public let expirationDate: Date?

    public init(
        activeEntitlementID: String?,
        activeProductIDs: Set<String>,
        expirationDate: Date?
    ) {
        self.activeEntitlementID = activeEntitlementID
        self.activeProductIDs = activeProductIDs
        self.expirationDate = expirationDate
    }
}

public struct SubscriptionPurchaseResult: Equatable, Sendable {
    public let customerState: SubscriptionCustomerState
    public let userCancelled: Bool

    public init(customerState: SubscriptionCustomerState, userCancelled: Bool) {
        self.customerState = customerState
        self.userCancelled = userCancelled
    }
}

public enum SubscriptionIntroEligibility: Equatable, Sendable {
    case eligible
    case ineligible
    case unknown
}

@MainActor
public protocol SubscriptionStorefrontProtocol: AnyObject {
    func currentOffering() async throws -> SubscriptionOfferingInfo?
    func fetchProducts(ids: [String]) async -> [SubscriptionProductInfo]
    func purchase(productID: String) async throws -> SubscriptionPurchaseResult
    func restorePurchases() async throws -> SubscriptionCustomerState
    func refreshCustomerState() async throws -> SubscriptionCustomerState
    func introEligibility(for productID: String) async -> SubscriptionIntroEligibility
    func setAttributionAttributes(_ attributes: [String: String])
}
