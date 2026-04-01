import SwiftUI

struct RewardCardRevealView: View {
    private enum Metrics {
        static let cardWidth: CGFloat = 300
        static let cardHeight: CGFloat = 480
        static let totalSpins = 4
    }

    let quote: RewardQuote
    var onCollect: () -> Void

    @State private var spinCount = 0
    @State private var isSpinning = false
    @State private var spinRotation: Double = 0
    @State private var flipRotation: Double = 0
    @State private var cardScale: CGFloat = 0.82
    @State private var intermediateFlashOpacity: CGFloat = 0
    @State private var revealWhiteFlashOpacity: CGFloat = 0
    @State private var showBurst = false
    @State private var showCollect = false

    @State private var spinSchedule: [RewardQuote.Rarity]

    init(
        quote: RewardQuote,
        onCollect: @escaping () -> Void = {}
    ) {
        self.quote = quote
        self.onCollect = onCollect
        _spinSchedule = State(initialValue: Self.buildSpinSchedule(finalRarity: quote.rarity))
    }

    var body: some View {
        ZStack {
            backgroundLayer

            if spinCount > 0 {
                rarityGlowLayer
            }

            if revealWhiteFlashOpacity > 0 {
                Color.white
                    .opacity(revealWhiteFlashOpacity)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .zIndex(20)
            }

            VStack(spacing: 0) {
                header
                    .padding(.top, 40)
                    .padding(.bottom, 36)

                cardZone

                indicators
                    .padding(.top, 38)

                if showCollect {
                    Button(action: onCollect) {
                        Text("Save to Collection")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.black)
                            .frame(width: 230)
                            .padding(.vertical, 14)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(.white)
                            )
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 28)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 20)
        }
        .animation(.easeInOut(duration: 0.25), value: showCollect)
    }

    private var backgroundLayer: some View {
        RadialGradient(
            colors: [
                Color(red: 0.16, green: 0.22, blue: 0.18).opacity(0.18),
                Color.black.opacity(0.96),
                Color.black
            ],
            center: .top,
            startRadius: 24,
            endRadius: 700
        )
        .ignoresSafeArea()
    }

    private var rarityGlowLayer: some View {
        RadialGradient(
            colors: [displayedRarity.glowColor, .clear],
            center: .center,
            startRadius: 40,
            endRadius: 420
        )
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .transition(.opacity)
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text("QUOTE UNLOCKED")
                .font(.caption2.weight(.medium))
                .tracking(3.5)
                .foregroundStyle(.white.opacity(0.3))

            Text(headerTitle)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white.opacity(0.9))
                .multilineTextAlignment(.center)
        }
    }

    private var cardZone: some View {
        ZStack {
            if showBurst {
                RewardRevealBurstView(rarity: quote.rarity)
                    .frame(width: 360, height: 360)
                    .transition(.opacity)
            }

            if intermediateFlashOpacity > 0 {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(Color.white.opacity(intermediateFlashOpacity))
                    .blur(radius: 42)
                    .frame(width: Metrics.cardWidth + 88, height: Metrics.cardHeight + 88)
                    .allowsHitTesting(false)
            }

            ZStack {
                frontFace
                    .opacity(isFrontVisible ? 1 : 0)

                backFace
                    .opacity(isFrontVisible ? 0 : 1)
            }
            .frame(width: Metrics.cardWidth, height: Metrics.cardHeight)
            .rotation3DEffect(
                .degrees(displayRotation),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.72
            )
            .scaleEffect(cardScale)
            .shadow(color: .black.opacity(0.7), radius: 34, y: 22)
            .contentShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .onTapGesture {
                handleTap()
            }
            .accessibilityAddTraits(.isButton)
        }
        .frame(width: Metrics.cardWidth + 50, height: Metrics.cardHeight + 50)
    }

    private var frontFace: some View {
        let rarity = displayedRarity

        return ZStack {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(.black)
                .overlay {
                    Image(rarity.assetName)
                        .resizable()
                        .scaledToFill()
                        .clipShape(.rect(cornerRadius: 30))
                }
                .overlay {
                    rarity.frontOverlayGradient
                        .clipShape(.rect(cornerRadius: 30))
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(rarity.strokeColor, lineWidth: 1)
                )

            VStack(spacing: 18) {
                HStack {
                    Text(displayedRarity.rawValue.uppercased())
                        .font(.caption2.weight(.bold))
                        .tracking(2.4)
                        .foregroundStyle(.white.opacity(0.86))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule(style: .continuous)
                                .fill(.black.opacity(0.34))
                        )

                    Spacer(minLength: 0)
                }

                Text("QUOTE OF THE DAY")
                    .font(.caption2.weight(.medium))
                    .tracking(3.2)
                    .foregroundStyle(.white.opacity(0.74))

                Text("Tap to unlock")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.94))

                Spacer(minLength: 0)
            }
            .padding(24)

            if !isRevealed {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [2.5, 7]))
                    .foregroundStyle(.white.opacity(0.06))
                    .padding(22)
            }
        }
        .rewardCardHolographicTilt(
            highlight: rarity.accentColor,
            cornerRadius: 30,
            isEnabled: !isSpinning
        )
    }

    private var backFace: some View {
        let rarity = quote.rarity

        return ZStack {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(rarity.quoteBackgroundGradient)
                .overlay {
                    RadialGradient(
                        colors: [
                            rarity.accentColor.opacity(0.10),
                            .clear
                        ],
                        center: .center,
                        startRadius: 12,
                        endRadius: 140
                    )
                    .clipShape(.rect(cornerRadius: 30))
                }
                .overlay {
                    rarity.quoteOverlayGradient
                        .clipShape(.rect(cornerRadius: 30))
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(rarity.strokeColor, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 0) {
                Text("\(quote.field) - \(quote.era)")
                    .font(.caption2.weight(.medium))
                    .tracking(2.2)
                    .foregroundStyle(.white.opacity(0.38))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.06))
                    )

                Spacer(minLength: 24)

                Text("\"")
                    .font(.system(size: 52, weight: .light, design: .serif))
                    .foregroundStyle(rarity.accentColor.opacity(0.72))
                    .frame(height: 36)

                Text(quote.text)
                    .font(.system(size: 18, weight: .regular, design: .serif))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)

                Text("- \(quote.author)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.top, 18)

                Spacer(minLength: 0)
            }
            .padding(24)
        }
        .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
        .rewardCardHolographicTilt(
            highlight: rarity.accentColor,
            cornerRadius: 30,
            isEnabled: !isSpinning
        )
    }

    @ViewBuilder
    private var indicators: some View {
        if !isRevealed {
            VStack(spacing: 14) {
                HStack(spacing: 16) {
                    ForEach(0..<Metrics.totalSpins, id: \.self) { index in
                        let completed = index < spinCount

                        Circle()
                            .fill(completed ? Color.black.opacity(0.62) : Color.white.opacity(0.28))
                            .overlay {
                                Circle()
                                    .stroke(completed ? Color.white.opacity(0.06) : Color.white.opacity(0.3), lineWidth: 1)
                            }
                            .frame(width: 38, height: 38)
                            .overlay {
                                Text(completed ? "" : "?")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(.white)
                            }
                            .scaleEffect(index == spinCount ? 1.14 : 1.0)
                            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: spinCount)
                    }
                }

                Text(spinCount < Metrics.totalSpins ? "Tap to spin" : "Tap to reveal")
                    .font(.caption.weight(.semibold))
                    .tracking(2.2)
                    .foregroundStyle(.white.opacity(0.46))

                Image(systemName: "arrow.up")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.35))
                    .offset(y: isSpinning ? -2 : 2)
                    .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: isSpinning)
            }
            .transition(.opacity)
        }
    }

    private var headerTitle: String {
        if isRevealed { return "Your quote for today" }
        if spinCount == 0 { return "A quote is waiting for you" }
        return "Keep spinning"
    }

    private var displayedRarity: RewardQuote.Rarity {
        guard spinCount > 0 else { return .common }
        return spinSchedule[min(spinCount - 1, Metrics.totalSpins - 1)]
    }

    private var isRevealed: Bool {
        spinCount >= Metrics.totalSpins + 1
    }

    private var displayRotation: Double {
        spinRotation + flipRotation
    }

    private var isFrontVisible: Bool {
        let normalized = normalizedAngle(displayRotation)
        return normalized <= 90 || normalized >= 270
    }

    private func handleTap() {
        guard !isSpinning, !isRevealed else { return }

        if spinCount < Metrics.totalSpins {
            performIntermediateSpin()
        } else {
            performFinalReveal()
        }
    }

    private func performIntermediateSpin() {
        isSpinning = true
        spinCount += 1

        withAnimation(.easeInOut(duration: 0.16)) {
            intermediateFlashOpacity = 0.32
        }

        withAnimation(.timingCurve(0.40, 0.00, 0.20, 1.00, duration: 0.35)) {
            spinRotation += 1080
            cardScale = 0.74
        }

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.20))
            withAnimation(.easeOut(duration: 0.16)) {
                intermediateFlashOpacity = 0
            }
        }

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.35))
            withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                cardScale = 0.82
            }
            isSpinning = false
        }
    }

    private func performFinalReveal() {
        isSpinning = true

        withAnimation(.easeIn(duration: 0.24)) {
            revealWhiteFlashOpacity = 0.92
        }

        withAnimation(.easeIn(duration: 1.0)) {
            spinRotation += 3600
            cardScale = 1.14
        }

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.92))
            withAnimation(.easeOut(duration: 0.75)) {
                revealWhiteFlashOpacity = 0
            }
        }

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.0))
            spinCount = Metrics.totalSpins + 1
            isSpinning = false

            withAnimation(.spring(response: 0.75, dampingFraction: 0.78)) {
                flipRotation = 180
                cardScale = 1.0
            }

            try? await Task.sleep(for: .seconds(0.10))
            withAnimation(.easeOut(duration: 0.22)) {
                showBurst = true
            }

            try? await Task.sleep(for: .seconds(1.0))
            withAnimation(.easeOut(duration: 0.30)) {
                showBurst = false
            }

            try? await Task.sleep(for: .seconds(0.1))
            withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                showCollect = true
            }
        }
    }

    private func normalizedAngle(_ value: Double) -> Double {
        let modulo = value.truncatingRemainder(dividingBy: 360)
        return modulo >= 0 ? modulo : modulo + 360
    }

    private static func buildSpinSchedule(finalRarity: RewardQuote.Rarity) -> [RewardQuote.Rarity] {
        var spins: [RewardQuote.Rarity] = []
        var previousRank = 0
        let targetRank = finalRarity.rank

        for index in 0..<Metrics.totalSpins {
            let isLast = index == Metrics.totalSpins - 1
            if isLast {
                spins.append(finalRarity)
            } else {
                let canUpgrade = previousRank < targetRank
                let upgradeRoll = Double.random(in: 0...1)
                if canUpgrade, upgradeRoll < 0.75 {
                    let nextRank = min(previousRank + 1, max(targetRank - 1, 0))
                    spins.append(Self.rarityFromRank(nextRank))
                    previousRank = nextRank
                } else {
                    spins.append(Self.rarityFromRank(previousRank))
                }
            }
        }

        return spins
    }

    private static func rarityFromRank(_ rank: Int) -> RewardQuote.Rarity {
        switch max(0, min(rank, 3)) {
        case 0: return .common
        case 1: return .rare
        case 2: return .epic
        default: return .legendary
        }
    }
}

// MARK: - Rarity Styling

private extension RewardQuote.Rarity {
    var color: Color { accentColor }
}

private struct RewardRevealBurstView: View {
    let rarity: RewardQuote.Rarity

    var body: some View {
        let count = rarity == .legendary ? 42 : 26

        ZStack {
            ForEach(0..<count, id: \.self) { index in
                let angle = (Double(index) / Double(max(count, 1))) * 2 * Double.pi
                let radius = CGFloat(70 + (index % 7) * 14)

                Circle()
                    .fill(rarity.color.opacity(0.85))
                    .frame(width: 4, height: 4)
                    .offset(
                        x: cos(angle) * radius,
                        y: sin(angle) * radius
                    )
                    .opacity(0.85)
            }
        }
        .blur(radius: rarity == .legendary ? 0.8 : 0.5)
    }
}

#Preview("Reward Reveal - Common") {
    RewardCardRevealView(
        quote: RewardQuote(
            text: "The future depends on what you do today.",
            author: "Mahatma Gandhi",
            field: "Leadership",
            era: "1869",
            rarity: .common
        )
    )
    .preferredColorScheme(.dark)
}

#Preview("Reward Reveal - Rare") {
    RewardCardRevealView(
        quote: RewardQuote(
            text: "Strength does not come from physical capacity. It comes from an indomitable will.",
            author: "Mahatma Gandhi",
            field: "Leadership",
            era: "1869",
            rarity: .rare
        )
    )
    .preferredColorScheme(.dark)
}

#Preview("Reward Reveal - Epic") {
    RewardCardRevealView(
        quote: RewardQuote(
            text: "The obstacle is the way.",
            author: "Marcus Aurelius",
            field: "Stoicism",
            era: "121 AD",
            rarity: .epic
        )
    )
    .preferredColorScheme(.dark)
}

#Preview("Reward Reveal - Legendary") {
    RewardCardRevealView(
        quote: RewardQuote(
            text: "Stay hungry, stay foolish.",
            author: "Steve Jobs",
            field: "Innovation",
            era: "2005",
            rarity: .legendary
        )
    )
    .preferredColorScheme(.dark)
}
