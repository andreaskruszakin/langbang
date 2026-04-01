import SwiftUI

/// Upgrade banner card for Settings, showing free plan status and upgrade CTA.
struct SettingsUpgradeBanner: View {
    let priceText: String
    let onUpgrade: () -> Void
    
    var body: some View {
        ZStack(alignment: .trailing) {
            // Decorative badge (right side)
            Image("Icon-iOS-Default-1024x1024")
                .resizable()
                .scaledToFit()
                .frame(width: 120, height: 120)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .rotationEffect(.degrees(-10))
                .offset(x: 45, y: 0)
                .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
            
            // Content
            VStack(alignment: .leading, spacing: 16) {
                // Header
                VStack(alignment: .leading, spacing: 6) {
                    Text("You're on a Free Plan")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                    
                    let bannerPart1 = Text("Enter flow with ")
                        .foregroundStyle(.white.opacity(0.8))
                    let bannerPart2 = Text(Image(systemName: "bolt.fill"))
                        .foregroundStyle(.white)
                    let bannerPart3 = Text(" Premium")
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                    Text("\(bannerPart1)\(bannerPart2)\(bannerPart3)")
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
                
                // CTA Button
                upgradeButton
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 20)
            .padding(.leading, 20)
            .padding(.trailing, 80)
        }
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.06, blue: 0.69),
                    Color(red: 0.33, green: 0.3, blue: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .padding(.horizontal, 16)
    }
    
    // MARK: - Upgrade Button
    
    @ViewBuilder
    private var upgradeButton: some View {
        let buttonContent = Button(action: onUpgrade) {
            ZStack {
                // 1. Static Text (Base)
                Text("Try for \(priceText)")
                    .font(.headline)
                    .foregroundStyle(.white)
                
                // 2. Moving Glow (Intense sweep)
                Text("Try for \(priceText)")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .blur(radius: 5)
                    .shimmer(speed: 3.5, delay: 2.5, isolated: true)
                
                // 3. Moving Shine (Sharp sweep)
                Text("Try for \(priceText)")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .shimmer(speed: 3.5, delay: 2.5, isolated: true)
                
                // 4. Static Border
                Capsule()
                    .strokeBorder(Color.white.opacity(0.2), lineWidth: 1)
                
                // 5. Moving Border Glow (Blurred)
                Capsule()
                    .strokeBorder(Color.white, lineWidth: 2)
                    .blur(radius: 4)
                    .shimmer(speed: 3.5, delay: 2.5, isolated: true)
                    .opacity(0.8)
                
                // 6. Moving Border Shine (Sharp)
                Capsule()
                    .strokeBorder(Color.white, lineWidth: 1.5)
                    .shimmer(speed: 3.5, delay: 2.5, isolated: true)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
        }
        
        if #available(iOS 26.0, *) {
            buttonContent.glassEffect(.regular.tint(.white.opacity(0.2)).interactive())
        } else {
            buttonContent.background(Capsule().foregroundStyle(.white.opacity(0.2)))
        }
    }
}

#Preview {
    SettingsUpgradeBanner(priceText: "0,00 UAH", onUpgrade: {})
        .padding(.top, 40)
        .preferredColorScheme(.dark)
        .background(Color(red: 0.10588, green: 0.10588, blue: 0.1106))
}
