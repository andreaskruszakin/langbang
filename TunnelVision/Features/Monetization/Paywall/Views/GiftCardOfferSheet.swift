import SwiftUI
import StoreKit
import SuperwallKit

// MARK: - Offer Type

enum GiftCardOfferType {
    case earlyMember   // First habit completed by free user
    case limitedOffer  // User cancelled free trial
    
    var badge: String {
        switch self {
        case .earlyMember: return "EARLY MEMBER OFFER"
        case .limitedOffer: return "Our last offer."
        }
    }
    
    var headline: String {
        switch self {
        case .earlyMember: return "Here is 50% off"
        case .limitedOffer: return "Here is 50% off"
        }
    }
    
    var subtitle: String {
        switch self {
        case .earlyMember: return "Everyone deserves focus"
        case .limitedOffer: return "Everyone deserves focus"
        }
    }
}

// MARK: - Gift Card Offer Sheet

struct GiftCardOfferSheet: View {
    let offerType: GiftCardOfferType
    var onDismiss: () -> Void = {}
    
    @StateObject private var viewModel = GiftCardOfferViewModel()
    
    // Mint color from reference
    private let mintColor = Color(red: 0.68, green: 1.0, blue: 0.82)
    
    init(offerType: GiftCardOfferType = .earlyMember, onDismiss: @escaping () -> Void = {}) {
        self.offerType = offerType
        self.onDismiss = onDismiss
    }
    
    var body: some View {
        ZStack {
            Color.black.opacity(0.8).ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Close button
                HStack {
                    Spacer()
                    Button(action: handleDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.7))
                            .padding(8)
                    }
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
                        Text("FREE")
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
                    featureRow(title: "Premium Badge", isFree: false, isPro: true)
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
                            Text("then \(regularPrice)/year")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.5))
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
            viewModel.loadProduct()
        }
        .onChange(of: viewModel.purchaseSuccess) { _, success in
            if success {
                onDismiss()
            }
        }
        .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
            Button("OK") { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }
    
    private func handleDismiss() {
        // Mark offer as shown when dismissed
        GiftCardOfferManager.shared.markOfferShown(offerType)
        onDismiss()
    }
    
    // MARK: - Components
    
    @ViewBuilder
    private var ctaButton: some View {
        if #available(iOS 26.0, *) {
            Button(action: { viewModel.purchase() }) {
                HStack(spacing: 8) {
                    if viewModel.isPurchasing {
                        ProgressView()
                            .tint(.black)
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
                        ProgressView()
                            .tint(.black)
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
final class GiftCardOfferViewModel: ObservableObject {
    @Published var isLoading = false
    @Published var isPurchasing = false
    @Published var errorMessage: String?
    @Published var purchaseSuccess = false
    @Published private(set) var product: StoreKit.Product?
    
    /// Get the introductory offer price if available
    var introOfferPrice: String? {
        guard let product = product,
              let introOffer = product.subscription?.introductoryOffer else {
            return nil
        }
        return introOffer.displayPrice
    }
    
    /// Get the regular yearly price
    var regularPrice: String? {
        product?.displayPrice
    }
    
    func loadProduct() {
        guard product == nil && !isLoading else { return }
        isLoading = true
        
        Task {
            do {
                let products = try await StoreKit.Product.products(for: [PaywallProductIds.yearlyIntro])
                product = products.first
                
                #if DEBUG
                if let product = product {
                    print("[GiftCardVM] Loaded product: \(product.id)")
                    if let intro = product.subscription?.introductoryOffer {
                        print("[GiftCardVM] Intro offer: \(intro.displayPrice) - \(intro.paymentMode)")
                    }
                }
                #endif
            } catch {
                #if DEBUG
                print("[GiftCardVM] Failed to load product: \(error)")
                #endif
            }
            isLoading = false
        }
    }
    
    func purchase() {
        guard let product = product else {
            errorMessage = "Product not loaded. Please try again."
            return
        }
        
        isPurchasing = true
        errorMessage = nil
        
        Task {
            do {
                let result = try await product.purchase()
                
                switch result {
                case .success(let verification):
                    switch verification {
                    case .verified(let transaction):
                        await transaction.finish()
                        purchaseSuccess = true
                        
                        // Update Superwall status
                        let premiumEntitlement = SuperwallKit.Entitlement(id: "premium")
                        SuperwallKit.Superwall.shared.subscriptionStatus = .active(Set([premiumEntitlement]))
                        
                        // Sync premium status to database so other users can see the PRO badge
                        await SubscriptionManager.shared.syncPremiumStatusToDatabase()
                        
                        #if DEBUG
                        print("[GiftCardVM] Purchase successful with intro offer!")
                        #endif
                        
                    case .unverified(_, let error):
                        errorMessage = "Verification failed: \(error.localizedDescription)"
                    }
                    
                case .userCancelled:
                    #if DEBUG
                    print("[GiftCardVM] User cancelled")
                    #endif
                    
                case .pending:
                    errorMessage = "Purchase is pending approval"
                    
                @unknown default:
                    errorMessage = "Unknown purchase result"
                }
            } catch {
                errorMessage = "Purchase failed: \(error.localizedDescription)"
            }
            
            isPurchasing = false
        }
    }
}

// MARK: - Gift Card Offer Manager

/// Manages when to show gift card offers based on user state
@MainActor
final class GiftCardOfferManager: ObservableObject {
    static let shared = GiftCardOfferManager()
    
    private let defaults = UserDefaults.standard
    
    // UserDefaults keys
    private enum Keys {
        static let hasCompletedFirstHabit = "giftcard_hasCompletedFirstHabit"
        static let hasShownEarlyMemberOffer = "giftcard_hasShownEarlyMemberOffer"
        static let hasShownLimitedOffer = "giftcard_hasShownLimitedOffer"
        static let wasInTrial = "giftcard_wasInTrial"
    }
    
    @Published var shouldShowEarlyMemberOffer = false
    @Published var shouldShowLimitedOffer = false
    
    private init() {}
    
    // MARK: - Early Member Offer (First Habit Completed)
    
    /// Call when user completes their first habit
    func onFirstHabitCompleted() {
        guard !defaults.bool(forKey: Keys.hasCompletedFirstHabit) else { return }
        
        // Mark first habit as completed
        defaults.set(true, forKey: Keys.hasCompletedFirstHabit)
        
        // Check if should show offer
        checkEarlyMemberOffer()
    }
    
    /// Check if Early Member offer should show
    func checkEarlyMemberOffer() {
        // Don't show if already premium
        guard !SubscriptionManager.shared.isPremium else { return }
        
        // Don't show if already shown
        guard !defaults.bool(forKey: Keys.hasShownEarlyMemberOffer) else { return }
        
        // Only show if first habit was completed
        guard defaults.bool(forKey: Keys.hasCompletedFirstHabit) else { return }
        
        shouldShowEarlyMemberOffer = true
    }
    
    // MARK: - Limited Offer (Trial Cancelled)
    
    /// Call on app launch to track trial status
    func trackTrialStatus() async {
        // Check current subscription status
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result {
                if transaction.productID == PaywallProductIds.yearly ||
                   transaction.productID == PaywallProductIds.monthly ||
                   transaction.productID == PaywallProductIds.yearlyIntro {
                    // User has active subscription - mark as was in trial if in trial period
                    if let expirationDate = transaction.expirationDate,
                       expirationDate > Date() {
                        // Check if this is a trial (introductory offer)
                        // Use offer.type for iOS 17.2+ compatibility
                        if let offer = transaction.offer, offer.type == .introductory {
                            defaults.set(true, forKey: Keys.wasInTrial)
                        }
                    }
                    return
                }
            }
        }
        
        // No active entitlement - check if user was previously in trial
        if defaults.bool(forKey: Keys.wasInTrial) {
            // User was in trial but no longer has subscription = cancelled
            checkLimitedOffer()
        }
    }
    
    /// Check if Limited offer should show
    func checkLimitedOffer() {
        // Don't show if already premium
        guard !SubscriptionManager.shared.isPremium else { return }
        
        // Don't show if already shown
        guard !defaults.bool(forKey: Keys.hasShownLimitedOffer) else { return }
        
        // Only show if user was in trial before
        guard defaults.bool(forKey: Keys.wasInTrial) else { return }
        
        shouldShowLimitedOffer = true
    }
    
    // MARK: - Mark Shown
    
    func markOfferShown(_ type: GiftCardOfferType) {
        switch type {
        case .earlyMember:
            defaults.set(true, forKey: Keys.hasShownEarlyMemberOffer)
            shouldShowEarlyMemberOffer = false
        case .limitedOffer:
            defaults.set(true, forKey: Keys.hasShownLimitedOffer)
            shouldShowLimitedOffer = false
        }
    }
    
    // MARK: - Reset (for testing)
    
    #if DEBUG
    func resetAll() {
        defaults.removeObject(forKey: Keys.hasCompletedFirstHabit)
        defaults.removeObject(forKey: Keys.hasShownEarlyMemberOffer)
        defaults.removeObject(forKey: Keys.hasShownLimitedOffer)
        defaults.removeObject(forKey: Keys.wasInTrial)
        shouldShowEarlyMemberOffer = false
        shouldShowLimitedOffer = false
    }
    #endif
}

// MARK: - Preview

#Preview("Early Member") {
    GiftCardOfferSheet(offerType: .earlyMember)
}

#Preview("Limited Offer") {
    GiftCardOfferSheet(offerType: .limitedOffer)
}
