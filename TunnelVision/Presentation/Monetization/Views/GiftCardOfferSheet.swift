import SwiftUI
import Observation

// MARK: - Gift Card Offer Sheet

struct GiftCardOfferSheet: View {
    @Environment(GiftCardOfferManager.self) private var giftCardManager
    private let subscriptionManager: SubscriptionManagerProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let subscriptionStorefront: SubscriptionStorefrontProtocol
    let offerType: GiftCardOfferType
    var onDismiss: () -> Void = {}
    
    @State private var viewModel: GiftCardOfferViewModel
    
    // Mint color from reference
    private let mintColor = Color(red: 0.68, green: 1.0, blue: 0.82)
    
    init(
        offerType: GiftCardOfferType = .earlyMember,
        subscriptionManager: SubscriptionManagerProtocol,
        subscriptionStatusProvider: SubscriptionStatusProviding,
        subscriptionStorefront: SubscriptionStorefrontProtocol,
        onDismiss: @escaping () -> Void = {}
    ) {
        self.offerType = offerType
        self.subscriptionManager = subscriptionManager
        self.subscriptionStatusProvider = subscriptionStatusProvider
        self.subscriptionStorefront = subscriptionStorefront
        self.onDismiss = onDismiss
        _viewModel = State(
            initialValue: GiftCardOfferViewModel(
                subscriptionManager: subscriptionManager,
                subscriptionStatusProvider: subscriptionStatusProvider,
                subscriptionStorefront: subscriptionStorefront
            )
        )
    }
    
    var body: some View {
        ZStack {
            Color.black.opacity(0.8).ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Close button
                HStack {
                    Spacer()
                    Button("Close", systemImage: "xmark", action: handleDismiss)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(8)
                        .labelStyle(.iconOnly)
                    .disabled(viewModel.isPurchasing)
                }
                .padding(.trailing, 12)
                .padding(.top, 12)
                
                // Gift Card Image
                Image("giftcard") // Assumes asset name
                    .resizable()
                    .scaledToFit()
                    .frame(height: 120)
                    .rotationEffect(.degrees(-6))
                    .shadow(color: mintColor.opacity(0.2), radius: 20, x: 0, y: 0)
                    .padding(.top, 0)
                
                // Dynamic copy based on offer type
                VStack(spacing: 8) {
                    Text(offerType.badge)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(mintColor)
                    
                    Text(offerType.headline)
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(.white)
                    
                    Text(offerType.subtitle)
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.7))
                }
                .padding(.top, 24)
                .padding(.bottom, 32)
                
                // Comparison Table
                VStack(spacing: 0) {
                    // Header
                    HStack {
                        Spacer()
                        Text("Free")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.gray)
                            .frame(width: 50)
                        
                        HStack(spacing: 4) {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 10))
                            Text("PRO")
                        }
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(mintColor)
                        .clipShape(Capsule())
                        .frame(width: 70, alignment: .trailing)
                    }
                    .padding(.bottom, 12)
                    
                    // Rows
                    featureRow(title: "Unlimited Habits", isFree: false, isPro: true)
                    divider
                    featureRow(title: "Unlimited Visions", isFree: false, isPro: true)
                    divider
                    featureRow(title: "Scheduled Blocks", isFree: false, isPro: true)
                    divider
                    featureRow(title: "Widgets", isFree: false, isPro: true)
                    divider
                    featureRow(title: "Habit Analytics", isFree: false, isPro: true)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
                
                // CTA Button
                ctaButton
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
                
                // Price info
                if let price = viewModel.introOfferPrice {
                    VStack(spacing: 2) {
                        Text("\(price) for your first year")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white.opacity(0.9))
                        if let regularPrice = viewModel.regularPrice {
                            Text("Then \(regularPrice)/year, auto-renews unless canceled at least 24 hours before renewal.")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.5))
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(.bottom, 8)
                }
                
                Text("Offer expires when you close this screen")
                    .font(.caption)
                    .foregroundStyle(.gray)
                    .padding(.bottom, 24)
            }
            .frame(maxWidth: 340) // Card width similar to reference
            .background(Color(red: 0.11, green: 0.11, blue: 0.12)) // Dark grey card bg
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: .black.opacity(0.5), radius: 30, x: 0, y: 10)
        }
        .onAppear {
            viewModel.handleOfferPresented(type: offerType.badge)
        }
        .onDisappear {
            viewModel.handleOfferDismissed()
        }
        .onChange(of: viewModel.purchaseSuccess) { _, success in
            if success {
                onDismiss()
            }
        }
        .alert("Error", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK") { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }
    
    private func handleDismiss() {
        // Mark offer as shown when dismissed
        giftCardManager.markOfferShown(offerType)
        onDismiss()
    }
    
    // MARK: - Components
    
    @ViewBuilder
    private var ctaButton: some View {
        if #available(iOS 26.0, *) {
            Button(action: { viewModel.purchase() }) {
                HStack(spacing: 8) {
                    if viewModel.isPurchasing {
                        InlineLoadingView(tint: .black)
                    }
                    Text(viewModel.isPurchasing ? "Processing..." : "Claim Offer")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.glassProminent)
            .tint(mintColor)
            .foregroundStyle(.black)
            .disabled(viewModel.isPurchasing || viewModel.isLoading)
        } else {
            Button(action: { viewModel.purchase() }) {
                HStack(spacing: 8) {
                    if viewModel.isPurchasing {
                        InlineLoadingView(tint: .black)
                    }
                    Text(viewModel.isPurchasing ? "Processing..." : "Claim Offer")
                        .font(.headline)
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(mintColor)
                .clipShape(RoundedRectangle(cornerRadius: 25, style: .continuous))
                .shadow(color: mintColor.opacity(0.3), radius: 10, x: 0, y: 5)
            }
            .disabled(viewModel.isPurchasing || viewModel.isLoading)
            .opacity(viewModel.isPurchasing || viewModel.isLoading ? 0.6 : 1)
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.1))
            .frame(height: 1)
    }
    
    private func featureRow(title: String, isFree: Bool, isPro: Bool) -> some View {
        HStack {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white)
            
            Spacer()
            
            // Free Column
            Group {
                if isFree {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.white)
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 12, height: 2)
                }
            }
            .frame(width: 50)
            
            // Pro Column
            Group {
                if isPro {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(mintColor)
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 12, height: 2)
                }
            }
            .frame(width: 70)
        }
        .frame(height: 44)
    }
}

// MARK: - Gift Card Offer ViewModel

@MainActor
@Observable
final class GiftCardOfferViewModel {
    private let subscriptionManager: SubscriptionManagerProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let subscriptionStorefront: SubscriptionStorefrontProtocol
    var isLoading = false
    var isPurchasing = false
    var errorMessage: String?
    var purchaseSuccess = false
    private(set) var product: SubscriptionProductInfo?
    private(set) var regularYearlyProduct: SubscriptionProductInfo?
    private var loadProductTask: Task<Void, Never>?
    private var purchaseTask: Task<Void, Never>?
    
    /// Get the introductory offer price if available
    var introOfferPrice: String? {
        product?.introOffer?.localizedPrice
    }
    
    /// Get the regular yearly price
    var regularPrice: String? {
        regularYearlyProduct?.localizedPrice
    }
    
    init(
        subscriptionManager: SubscriptionManagerProtocol,
        subscriptionStatusProvider: SubscriptionStatusProviding,
        subscriptionStorefront: SubscriptionStorefrontProtocol
    ) {
        self.subscriptionManager = subscriptionManager
        self.subscriptionStatusProvider = subscriptionStatusProvider
        self.subscriptionStorefront = subscriptionStorefront
    }

    func handleOfferPresented(type: String) {
        subscriptionStorefront.setAttributionAttributes([
            "last_offer_type": type,
            "gift_card_offer_visible": "true"
        ])
        loadProduct()
    }

    func handleOfferDismissed() {
        loadProductTask?.cancel()
        subscriptionStorefront.setAttributionAttributes([
            "gift_card_offer_visible": "false"
        ])
    }

    func loadProduct() {
        guard product == nil && !isLoading else { return }
        isLoading = true
        
        loadProductTask?.cancel()
        loadProductTask = Task { [weak self] in
            guard let self else { return }
            defer { self.loadProductTask = nil }
            let products = await subscriptionStorefront.fetchProducts(
                ids: [PaywallProductIds.yearlyIntro, PaywallProductIds.yearly]
            )
            guard !Task.isCancelled else {
                self.isLoading = false
                return
            }
            self.product = products.first(where: { $0.id == PaywallProductIds.yearlyIntro })
            self.regularYearlyProduct = products.first(where: { $0.id == PaywallProductIds.yearly })
            
            #if DEBUG
            if let product = self.product {
                print("[GiftCardVM] Loaded product: \(product.id)")
                if let intro = product.introOffer {
                    print("[GiftCardVM] Intro offer: \(intro.localizedPrice) - \(intro.paymentMode)")
                }
            }
            #endif
            self.isLoading = false
        }
    }
    
    func purchase() {
        guard !isPurchasing else { return }
        guard let product = product else {
            errorMessage = "Product not loaded. Please try again."
            return
        }
        
        isPurchasing = true
        errorMessage = nil
        
        purchaseTask?.cancel()
        purchaseTask = Task { [weak self] in
            guard let self else { return }
            defer {
                self.isPurchasing = false
                self.purchaseTask = nil
            }
            do {
                let result = try await self.subscriptionStorefront.purchase(productID: product.id)

                if result.userCancelled {
                    #if DEBUG
                    print("[GiftCardVM] User cancelled")
                    #endif
                    self.isPurchasing = false
                    return
                }

                self.purchaseSuccess = true

                if let entitlementID = result.customerState.activeEntitlementID {
                    self.subscriptionStatusProvider.setActive(entitlementId: entitlementID)
                } else {
                    self.subscriptionStatusProvider.setInactive()
                }

                // Sync premium status to database so other users can see the PRO badge.
                await self.subscriptionManager.syncPremiumStatusToDatabase()

                #if DEBUG
                print("[GiftCardVM] Purchase successful with intro offer!")
                #endif
            } catch is CancellationError {
                #if DEBUG
                print("[GiftCardVM] Purchase cancelled")
                #endif
            } catch {
                self.errorMessage = "Purchase failed: \(error.localizedDescription)"
                #if DEBUG
                print("[GiftCardVM] Purchase failed: \(error.localizedDescription)")
                #endif
            }
        }
    }
}

// MARK: - Preview

#Preview("Early Member") {
    let factory = MockAppContainer()
    return GiftCardOfferSheet(
        offerType: .earlyMember,
        subscriptionManager: factory.system.subscriptionManager,
        subscriptionStatusProvider: factory.system.subscriptionStatusProvider,
        subscriptionStorefront: factory.system.subscriptionStorefront
    )
        .withAppContainer(factory)
}

#Preview("Limited Offer") {
    let factory = MockAppContainer()
    return GiftCardOfferSheet(
        offerType: .limitedOffer,
        subscriptionManager: factory.system.subscriptionManager,
        subscriptionStatusProvider: factory.system.subscriptionStatusProvider,
        subscriptionStorefront: factory.system.subscriptionStorefront
    )
        .withAppContainer(factory)
}
