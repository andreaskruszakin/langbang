import SwiftUI

/// Shock-value interstitial that visualises the user's projected lifetime
/// screen time as a dot grid.  Placed between the habit-change question
/// and the personalisation loader.
struct ScreenTimeImpactView: View {
    let screenTimeRange: ScreenTimeRange?
    var onContinue: () -> Void

    // MARK: - Animation State

    @State private var showHeader = false
    @State private var filledDots: Int = 0
    @State private var showLegend = false
    @State private var showButton = false

    // MARK: - Constants

    private let assumedAge: Int = 25
    private let lifeExpectancy: Int = 80
    private let dotSize: CGFloat = 16
    private let dotSpacing: CGFloat = 7

    // MARK: - Derived

    /// Projected years of life spent on the phone, tuned per tier
    /// to feel credible but uncomfortable.
    private var yearsOnPhone: Int {
        switch screenTimeRange {
        case .underOneHour:       return 5
        case .oneToThreeHours:    return 9
        case .threeToFourHours:   return 13
        case .fourToFiveHours:    return 17
        case .fiveToSevenHours:   return 21
        case .moreThanSevenHours: return 25
        case .none:               return 13
        }
    }

    /// Fixed 100 dots — each dot ≈ percentage of remaining life.
    private let totalDots: Int = 100

    /// Dots representing phone years (shown in red), scaled to 100.
    private var phoneDots: Int {
        let remaining = max(1, lifeExpectancy - assumedAge)
        return max(1, Int((Double(yearsOnPhone) / Double(remaining) * 100).rounded()))
    }

    /// Dots representing free years (shown in gray).
    private var freeDots: Int {
        totalDots - phoneDots
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)

            headerCallout
                .opacity(showHeader ? 1 : 0)

            Spacer(minLength: 24)

            dotGrid
                .frame(maxWidth: .infinity)

            Spacer(minLength: 20)

            legend
                .opacity(showLegend ? 1 : 0)

            Spacer(minLength: 20)

            primaryCTA
        }
        .task { await animate() }
    }

    // MARK: - Header Callout

    private var headerCallout: some View {
        VStack(spacing: 8) {
            Text("You're on track to spend")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)

            Text("\(yearsOnPhone) years")
                .font(.system(size: 56, weight: .black))
                .foregroundStyle(Color.red)

            Text("of your life on your phone")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
        }
        .multilineTextAlignment(.center)
        // Wrap instead of truncating at large text sizes: the sentence is the point of the screen.
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Dot Grid (1 dot = 1 year)

    private let gridColumns = 10

    private var dotGrid: some View {
        let cell = dotSize + dotSpacing
        let rows = Int(ceil(Double(totalDots) / Double(gridColumns)))
        let gridWidth = CGFloat(gridColumns) * cell - dotSpacing
        let gridHeight = CGFloat(rows) * cell - dotSpacing

        return Canvas { context, size in
            let offsetX = (size.width - gridWidth) / 2

            for row in 0..<rows {
                for col in 0..<gridColumns {
                    let index = row * gridColumns + col
                    guard index < totalDots else { continue }

                    let x = offsetX + CGFloat(col) * cell
                    let y = CGFloat(row) * cell
                    let rect = CGRect(x: x, y: y, width: dotSize, height: dotSize)
                    let circle = Circle().path(in: rect)

                    let isPhoneDot = index >= freeDots
                    let isRevealed = index >= freeDots && (index - freeDots) < filledDots

                    if isPhoneDot {
                        context.fill(circle, with: .color(isRevealed ? Color.red : Color.white.opacity(0.12)))
                    } else {
                        context.fill(circle, with: .color(Color.white.opacity(0.25)))
                    }
                }
            }
        }
        .frame(width: gridWidth + dotSpacing, height: gridHeight + dotSpacing)
    }

    // MARK: - Legend

    private var legend: some View {
        VStack(alignment: .leading, spacing: 12) {
            legendItem(color: Color.white.opacity(0.25), label: "Life remaining")
            legendItem(color: Color.red, label: "\(yearsOnPhone) years spent looking down at your phone")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func legendItem(color: Color, label: String) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(color)
                .frame(width: 14, height: 14)

            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
        }
    }

    // MARK: - CTA

    private var primaryCTA: some View {
        VStack(spacing: 14) {
            Group {
                if #available(iOS 26.0, *) {
                    Button(action: onContinue) {
                        Text("Continue")
                            .font(.headline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .foregroundStyle(.black)
                    }
                    .tint(.white)
                    .buttonStyle(.glassProminent)
                } else {
                    Button(action: onContinue) {
                        Text("Continue")
                            .font(.headline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .foregroundStyle(.black)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Color.white)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .opacity(showButton ? 1 : 0)
        .padding(.bottom, 24)
    }

    // MARK: - Animation Sequence

    @MainActor
    private func animate() async {
        // Show header first
        withAnimation(.easeOut(duration: 0.4)) {
            showHeader = true
        }

        try? await Task.sleep(for: .milliseconds(600))

        // Fill red dots one by one
        for i in 1...phoneDots {
            filledDots = i
            try? await Task.sleep(for: .milliseconds(40))
        }

        try? await Task.sleep(for: .milliseconds(300))

        withAnimation(.easeOut(duration: 0.35)) {
            showLegend = true
        }

        try? await Task.sleep(for: .milliseconds(200))

        withAnimation(.easeOut(duration: 0.3)) {
            showButton = true
        }
    }
}

// MARK: - Previews

#Preview("5-7 hours") {
    ZStack {
        FluidAuroraBackground()
        ScreenTimeImpactView(screenTimeRange: .fiveToSevenHours) {}
            .padding(.horizontal, 20)
            .padding(.top, 108)
    }
}

#Preview("3-4 hours") {
    ZStack {
        FluidAuroraBackground()
        ScreenTimeImpactView(screenTimeRange: .threeToFourHours) {}
            .padding(.horizontal, 20)
            .padding(.top, 108)
    }
}
