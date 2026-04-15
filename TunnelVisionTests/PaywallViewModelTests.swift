import XCTest
@testable import TunnelVision

final class PaywallViewModelTests: XCTestCase {
    @MainActor
    func testEligibleIntroOfferUpdatesCTAAndPricingCopyForSelectedPlan() async {
        let storefront = TestSubscriptionStorefront(
            offering: SubscriptionOfferingInfo(
                identifier: "default",
                yearlyProduct: makeProduct(
                    id: PaywallProductIds.yearlyIntro,
                    price: 59.99,
                    localizedPrice: "$59.99",
                    introOffer: makeFreeTrial(periodUnit: .week, value: 1)
                ),
                monthlyProduct: makeProduct(
                    id: PaywallProductIds.monthly,
                    price: 17.99,
                    localizedPrice: "$17.99",
                    introOffer: makeFreeTrial(periodUnit: .day, value: 3)
                )
            ),
            introEligibilities: [
                PaywallProductIds.yearlyIntro: .eligible,
                PaywallProductIds.monthly: .eligible
            ]
        )
        let viewModel = makeViewModel(storefront: storefront)

        await viewModel.loadProducts()

        XCTAssertEqual(viewModel.ctaTitle(for: .yearly), "Try free for 7 days")
        XCTAssertEqual(viewModel.ctaSubtitle(for: .yearly), "Then $59.99/year")
        XCTAssertEqual(viewModel.pricingSubtitle(for: .monthly), "3 days free trial")
        XCTAssertEqual(
            viewModel.trialNoticeText(for: .yearly),
            "We’ll notify you 24h before your 7-day trial ends."
        )
        XCTAssertTrue(viewModel.hasFreeTrial(for: .yearly))
        XCTAssertTrue(viewModel.hasFreeTrial(for: .monthly))
    }

    @MainActor
    func testIneligibleIntroOfferFallsBackToStandardSubscriptionCopy() async {
        let storefront = TestSubscriptionStorefront(
            offering: SubscriptionOfferingInfo(
                identifier: "default",
                yearlyProduct: makeProduct(
                    id: PaywallProductIds.yearlyIntro,
                    price: 59.99,
                    localizedPrice: "$59.99",
                    introOffer: makeFreeTrial(periodUnit: .week, value: 1)
                ),
                monthlyProduct: makeProduct(
                    id: PaywallProductIds.monthly,
                    price: 17.99,
                    localizedPrice: "$17.99",
                    introOffer: makeFreeTrial(periodUnit: .day, value: 3)
                )
            ),
            introEligibilities: [
                PaywallProductIds.yearlyIntro: .ineligible,
                PaywallProductIds.monthly: .ineligible
            ]
        )
        let viewModel = makeViewModel(storefront: storefront)

        await viewModel.loadProducts()

        XCTAssertEqual(viewModel.ctaTitle(for: .yearly), "Continue with 12 months")
        XCTAssertEqual(viewModel.pricingSubtitle(for: .yearly), "Cancel anytime")
        XCTAssertEqual(
            viewModel.billingDisclosureText(for: .yearly),
            "Subscription auto-renews at $59.99/year unless canceled at least 24 hours before the end of the current period."
        )
        XCTAssertFalse(viewModel.hasFreeTrial(for: .yearly))
        XCTAssertNil(viewModel.trialNoticeText(for: .yearly))
    }

    @MainActor
    func testOnboardingLegalDescriptionUsesConfiguredIntroOfferDurations() async {
        let storefront = TestSubscriptionStorefront(
            offering: SubscriptionOfferingInfo(
                identifier: "default",
                yearlyProduct: makeProduct(
                    id: PaywallProductIds.yearlyIntro,
                    price: 59.99,
                    localizedPrice: "$59.99",
                    introOffer: makeFreeTrial(periodUnit: .week, value: 1)
                ),
                monthlyProduct: makeProduct(
                    id: PaywallProductIds.monthly,
                    price: 17.99,
                    localizedPrice: "$17.99",
                    introOffer: makeFreeTrial(periodUnit: .day, value: 3)
                )
            ),
            introEligibilities: [:]
        )
        let viewModel = makeViewModel(storefront: storefront)

        await viewModel.loadProducts()
        let description = viewModel.onboardingLegalDescription(
            monthlyPriceText: "$17.99/month",
            yearlyPriceText: "$59.99/year"
        )

        XCTAssertTrue(description.contains("3 days free"))
        XCTAssertTrue(description.contains("7 days free"))
        XCTAssertTrue(description.contains("Prices vary by storefront and local currency."))
    }

    @MainActor
    private func makeViewModel(storefront: TestSubscriptionStorefront) -> PaywallViewModel {
        PaywallViewModel(
            subscriptionManager: TestSubscriptionManager(),
            subscriptionStatusProvider: TestSubscriptionStatusProvider(),
            subscriptionStorefront: storefront,
            analyticsService: nil
        )
    }

    private func makeProduct(
        id: String,
        price: Decimal,
        localizedPrice: String,
        introOffer: SubscriptionIntroOfferInfo?
    ) -> SubscriptionProductInfo {
        SubscriptionProductInfo(
            id: id,
            price: price,
            localizedPrice: localizedPrice,
            currencyCode: "USD",
            introOffer: introOffer
        )
    }

    private func makeFreeTrial(
        periodUnit: SubscriptionPeriodInfo.Unit,
        value: Int
    ) -> SubscriptionIntroOfferInfo {
        SubscriptionIntroOfferInfo(
            price: 0,
            localizedPrice: "$0.00",
            paymentMode: .freeTrial,
            period: SubscriptionPeriodInfo(unit: periodUnit, value: value)
        )
    }
}

@MainActor
private final class TestSubscriptionManager: SubscriptionManagerProtocol {
    var isPremium: Bool = false
    var canUseScheduleAppBlocking: Bool = false

    func canCreateHabit(currentCount: Int) -> Bool { true }
    func canCreateVision(currentCount: Int) -> Bool { true }
    func fetchHabitCount() async -> Int { 0 }
    func fetchVisionCount() async -> Int { 0 }
    func syncPremiumStatusToDatabase() async {}
}

@MainActor
private final class TestSubscriptionStatusProvider: SubscriptionStatusProviding {
    var isActive: Bool = false

    func setActive(entitlementId: String) {
        isActive = true
    }

    func setInactive() {
        isActive = false
    }
}

@MainActor
private final class TestSubscriptionStorefront: SubscriptionStorefrontProtocol {
    let offering: SubscriptionOfferingInfo?
    let introEligibilities: [String: SubscriptionIntroEligibility]

    init(
        offering: SubscriptionOfferingInfo?,
        introEligibilities: [String: SubscriptionIntroEligibility]
    ) {
        self.offering = offering
        self.introEligibilities = introEligibilities
    }

    func currentOffering() async throws -> SubscriptionOfferingInfo? {
        offering
    }

    func fetchProducts(ids: [String]) async -> [SubscriptionProductInfo] {
        [offering?.yearlyProduct, offering?.monthlyProduct]
            .compactMap { $0 }
            .filter { ids.contains($0.id) }
    }

    func purchase(productID: String) async throws -> SubscriptionPurchaseResult {
        SubscriptionPurchaseResult(
            customerState: SubscriptionCustomerState(
                activeEntitlementID: "premium",
                activeProductIDs: [productID],
                expirationDate: nil
            ),
            userCancelled: false
        )
    }

    func restorePurchases() async throws -> SubscriptionCustomerState {
        SubscriptionCustomerState(activeEntitlementID: nil, activeProductIDs: [], expirationDate: nil)
    }

    func refreshCustomerState() async throws -> SubscriptionCustomerState {
        SubscriptionCustomerState(activeEntitlementID: nil, activeProductIDs: [], expirationDate: nil)
    }

    func introEligibility(for productID: String) async -> SubscriptionIntroEligibility {
        introEligibilities[productID] ?? .unknown
    }

    func setAttributionAttributes(_ attributes: [String: String]) {}
}
