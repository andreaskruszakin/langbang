import SwiftUI

// MARK: - HabitMomentumView

struct HabitMomentumView: View {
    let display: HabitMomentumDisplay

    private let cardCornerRadius: CGFloat = 28
    private let weekRowHorizontalInset: CGFloat = 6
    private let dayIndicatorSize: CGFloat = 34
    private let sharedAccent = DSColors.buddyGreen
    @State private var displayedMomentumCount: Int = 0
    @State private var displayedTone: HabitMomentumDisplay.Tone = .active
    @State private var animationTask: Task<Void, Never>?
    @State private var hasRunInitialPresentationAnimation = false

    init(display: HabitMomentumDisplay) {
        self.display = display
        _displayedMomentumCount = State(initialValue: 0)
        _displayedTone = State(initialValue: display.initialTone)
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 6) {
                HStack(alignment: .center, spacing: 8) {
                    momentumValue

                    momentumBolt
                }
                .frame(maxWidth: .infinity, alignment: .center)

                Text("Momentum")
                    .font(.system(.title, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.78))

                // `HabitMomentumCalculator`: +1 for each planned day done, -1 for each one
                // missed (never below 0), and a skipped day changes nothing.
                Text("Up one for every planned day you do this, down one for every day you miss.")
                    .font(.system(.footnote, weight: .regular))
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let sharedWeekDisplay = display.sharedWeekDisplay {
                sharedWeekStrip(sharedWeekDisplay)
            } else {
                weekStrip
            }

            momentumExplanation
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(momentumBackground)
        .clipShape(.rect(cornerRadius: cardCornerRadius))
        .transaction { transaction in
            transaction.disablesAnimations = false
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Momentum \(display.momentumCount). \(display.completionsCount) completions total.")
        .onAppear {
            runInitialPresentationAnimation()
        }
        .onChange(of: display.animationState) { _, _ in
            if hasRunInitialPresentationAnimation {
                runMomentumAnimation()
            } else {
                runInitialPresentationAnimation()
            }
        }
        .onDisappear {
            animationTask?.cancel()
            hasRunInitialPresentationAnimation = false
        }
    }

    // MARK: - Header

    private var momentumValue: some View {
        Text(displayedMomentumCount.formatted())
            .font(.system(size: 71, weight: .bold))
            .monospacedDigit()
            .contentTransition(.numericText(countsDown: display.animationStyle == .decrease))
            .foregroundStyle(momentumValueColor)
            .opacity(displayedTone == .muted ? 0.72 : 1)
            .shadow(color: Color(red: 47 / 255, green: 47 / 255, blue: 47 / 255).opacity(momentumShadowOpacity(0.43)), radius: 9.264, x: 0, y: 9.264)
            .shadow(color: .black.opacity(momentumShadowOpacity(0.09)), radius: 1.992, x: 0, y: 1.992)
            .shadow(color: .black.opacity(momentumShadowOpacity(0.13)), radius: 4.788, x: 0, y: 4.788)
            .shadow(color: .black.opacity(momentumShadowOpacity(0.16)), radius: 9.016, x: 0, y: 9.016)
            .shadow(color: .black.opacity(momentumShadowOpacity(0.18)), radius: 16.082, x: 0, y: 16.082)
            .shadow(color: .black.opacity(momentumShadowOpacity(0.22)), radius: 30.08, x: 0, y: 30.08)
            .shadow(color: .black.opacity(momentumShadowOpacity(0.31)), radius: 72, x: 0, y: 72)
    }

    // MARK: - Icon

    private var momentumBolt: some View {
        Image(systemName: "bolt.fill")
            .font(.system(size: 74, weight: .bold))
            .foregroundStyle(momentumBoltGradient)
            .opacity(displayedTone == .muted ? 0.76 : 1)
            .rotationEffect(.degrees(6))
            .offset(y: -2)
            .shadow(color: .white.opacity(displayedTone == .muted ? 0.05 : 0.14), radius: 1, x: -0.5, y: -0.5)
            .shadow(color: .black.opacity(displayedTone == .muted ? 0.16 : 0.28), radius: 1.5, x: 0, y: 1)
            .shadow(color: .black.opacity(displayedTone == .muted ? 0.12 : 0.24), radius: 10, x: 0, y: 6)
    }

    // MARK: - Background

    private var momentumBackground: some View {
        RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        DSColors.gray10,
                        DSColors.gray07,
                        DSColors.gray05
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay { glowOverlay }
            .overlay(
                RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
            )
    }

    // MARK: - Glow

    private var glowOverlay: some View {
        ZStack {
            Circle()
                .fill(.white.opacity(glowOpacity(0.12)))
                .frame(width: 108, height: 108)
                .blur(radius: 28)
                .offset(x: -74, y: -88)

            Circle()
                .fill(.white.opacity(glowOpacity(0.10)))
                .frame(width: 132, height: 132)
                .blur(radius: 34)
                .offset(x: 0, y: -82)

            Circle()
                .fill(.white.opacity(glowOpacity(0.08)))
                .frame(width: 120, height: 120)
                .blur(radius: 30)
                .offset(x: 78, y: -72)

            LinearGradient(
                colors: [
                    .white.opacity(glowOpacity(0.03)),
                    .clear,
                    .black.opacity(0.32)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .clipShape(.rect(cornerRadius: cardCornerRadius))
    }

    // MARK: - Week Strip

    private var weekStrip: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                ForEach(display.dayDisplays) { day in
                    VStack(spacing: 10) {
                        dayIndicator(for: day.state)
                        Text(day.label)
                            .font(.system(.caption2, weight: .bold))
                            .foregroundStyle(dayLabelColor(for: day.state))
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                }
            }
            .padding(.horizontal, weekRowHorizontalInset)
            .padding(.vertical, 18)
        }
    }

    // MARK: - Explanation

    private var momentumExplanation: some View {
        Text(momentumExplanationText)
            .font(.system(.footnote, weight: .medium))
            .foregroundStyle(.white.opacity(0.68))
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 0)
    }

    // MARK: - Day Indicator

    @ViewBuilder
    private func dayIndicator(for state: HabitMomentumDayDisplay.State) -> some View {
        switch state {
        case .completed:
            Circle()
                .fill(Color.white)
                .frame(width: dayIndicatorSize, height: dayIndicatorSize)
                .overlay {
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .black))
                        .foregroundStyle(.black.opacity(0.8))
                }
                .shadow(color: Color.orange.opacity(0.35), radius: 14, x: 0, y: 4)
        case .current:
            Circle()
                .fill(Color.white.opacity(0.05))
                .frame(width: dayIndicatorSize, height: dayIndicatorSize)
                .overlay {
                    Circle()
                        .stroke(Color.white.opacity(0.75), lineWidth: 2.5)
                    Circle()
                        .fill(Color.white)
                        .frame(width: 7, height: 7)
                }
        case .upcoming:
            Circle()
                .fill(Color.white.opacity(0.10))
                .frame(width: dayIndicatorSize, height: dayIndicatorSize)
        case .inactive:
            Circle()
                .fill(Color.white.opacity(0.05))
                .frame(width: dayIndicatorSize, height: dayIndicatorSize)
        }
    }

    // MARK: - Day Label

    private func dayLabelColor(for state: HabitMomentumDayDisplay.State) -> Color {
        switch state {
        case .completed:
            return .white
        case .current:
            return .white
        case .upcoming:
            return .white.opacity(0.35)
        case .inactive:
            return .white.opacity(0.35)
        }
    }

    // MARK: - Animation

    private func runInitialPresentationAnimation() {
        animationTask?.cancel()
        hasRunInitialPresentationAnimation = true
        displayedMomentumCount = 0
        displayedTone = display.tone

        let targetMomentumCount = display.momentumCount
        guard targetMomentumCount > 0 else { return }

        animationTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(360))
            guard !Task.isCancelled else { return }

            var transaction = Transaction(animation: .spring(response: 0.5, dampingFraction: 0.84))
            transaction.disablesAnimations = false
            withTransaction(transaction) {
                displayedMomentumCount = targetMomentumCount
            }
        }
    }

    private func runMomentumAnimation() {
        animationTask?.cancel()
        displayedMomentumCount = display.initialMomentumCount
        displayedTone = display.initialTone

        let countChanged = display.initialMomentumCount != display.momentumCount
        let toneChanged = display.initialTone != display.tone
        guard countChanged || toneChanged else { return }

        let targetMomentumCount = display.momentumCount
        let targetTone = display.tone

        animationTask = Task { @MainActor in
            try? await Task.sleep(for: animationLeadDelay)
            guard !Task.isCancelled else { return }

            withAnimation(momentumToneAnimation) {
                displayedTone = targetTone
            }

            withAnimation(momentumCountAnimation) {
                displayedMomentumCount = targetMomentumCount
            }
        }
    }

    private var animationLeadDelay: Duration {
        switch display.animationStyle {
        case .steady:
            return .zero
        case .increase, .decrease:
            // Let the detail sheet finish its initial no-animation phase
            // so the baseline value is visible before the count transition.
            return .milliseconds(320)
        }
    }

    private var momentumValueColor: Color {
        displayedTone == .muted ? Color(white: 0.60) : .white
    }

    private var momentumExplanationText: String {
        display.sharedWeekDisplay?.summary
            ?? "Skipping a day on purpose keeps it where it is. Finish today to add one."
    }

    private var momentumBoltGradient: LinearGradient {
        let colors: [Color]
        if displayedTone == .muted {
            colors = [
                Color(white: 0.64),
                Color(white: 0.50),
                Color(white: 0.40)
            ]
        } else {
            colors = [
                .white,
                Color(white: 0.88),
                Color(white: 0.78)
            ]
        }

        return LinearGradient(
            colors: colors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private func glowOpacity(_ base: Double) -> Double {
        displayedTone == .muted ? base * 0.3 : base
    }

    private func momentumShadowOpacity(_ base: Double) -> Double {
        displayedTone == .muted ? base * 0.30 : base
    }

    private var momentumCountAnimation: Animation {
        switch display.animationStyle {
        case .decrease:
            return .easeInOut(duration: 0.74)
        case .increase:
            return .spring(response: 0.45, dampingFraction: 0.82)
        case .steady:
            return .default
        }
    }

    private var momentumToneAnimation: Animation {
        switch display.animationStyle {
        case .decrease:
            return .smooth(duration: 0.6, extraBounce: 0)
        case .increase:
            return .easeInOut(duration: 0.42)
        case .steady:
            return .default
        }
    }

    // MARK: - Shared Week

    private func sharedWeekStrip(_ sharedWeekDisplay: HabitBuddyUpDisplay) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HabitBuddyWeekGrid(
                display: sharedWeekDisplay,
                accent: sharedAccent,
                style: .embedded
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 2)
    }

}

// MARK: - Previews

#Preview {
    ZStack {
        AppBackground()
        HabitMomentumView(
            display: HabitMomentumDisplay(
                momentumCount: 14,
                completionsCount: 20,
                initialMomentumCount: 13,
                initialTone: .active,
                tone: .active,
                animationStyle: .increase,
                sharedWeekDisplay: nil,
                dayDisplays: [
                    HabitMomentumDayDisplay(id: 0, label: "Mo", state: .upcoming),
                    HabitMomentumDayDisplay(id: 1, label: "Tu", state: .upcoming),
                    HabitMomentumDayDisplay(id: 2, label: "We", state: .upcoming),
                    HabitMomentumDayDisplay(id: 3, label: "Th", state: .completed),
                    HabitMomentumDayDisplay(id: 4, label: "Fr", state: .upcoming),
                    HabitMomentumDayDisplay(id: 5, label: "Sa", state: .upcoming),
                    HabitMomentumDayDisplay(id: 6, label: "Su", state: .upcoming)
                ]
            )
        )
            .padding()
    }
    .preferredColorScheme(.dark)
}

#Preview("Momentum Number Effect") {
    ZStack {
        Color.black
            .ignoresSafeArea()

        HabitMomentumView(
            display: HabitMomentumDisplay(
                momentumCount: 14,
                completionsCount: 20,
                initialMomentumCount: 13,
                initialTone: .active,
                tone: .active,
                animationStyle: .increase,
                sharedWeekDisplay: nil,
                dayDisplays: [
                    HabitMomentumDayDisplay(id: 0, label: "Mo", state: .upcoming),
                    HabitMomentumDayDisplay(id: 1, label: "Tu", state: .upcoming),
                    HabitMomentumDayDisplay(id: 2, label: "We", state: .upcoming),
                    HabitMomentumDayDisplay(id: 3, label: "Th", state: .completed),
                    HabitMomentumDayDisplay(id: 4, label: "Fr", state: .upcoming),
                    HabitMomentumDayDisplay(id: 5, label: "Sa", state: .upcoming),
                    HabitMomentumDayDisplay(id: 6, label: "Su", state: .upcoming)
                ]
            )
        )
        .frame(width: 220, height: 180)
    }
    .preferredColorScheme(.dark)
}

#Preview("Momentum Decrease Effect") {
    ZStack {
        Color.black
            .ignoresSafeArea()

        HabitMomentumView(
            display: HabitMomentumDisplay(
                momentumCount: 14,
                completionsCount: 20,
                initialMomentumCount: 15,
                initialTone: .active,
                tone: .muted,
                animationStyle: .decrease,
                sharedWeekDisplay: nil,
                dayDisplays: [
                    HabitMomentumDayDisplay(id: 0, label: "Mo", state: .upcoming),
                    HabitMomentumDayDisplay(id: 1, label: "Tu", state: .upcoming),
                    HabitMomentumDayDisplay(id: 2, label: "We", state: .upcoming),
                    HabitMomentumDayDisplay(id: 3, label: "Th", state: .current),
                    HabitMomentumDayDisplay(id: 4, label: "Fr", state: .upcoming),
                    HabitMomentumDayDisplay(id: 5, label: "Sa", state: .upcoming),
                    HabitMomentumDayDisplay(id: 6, label: "Su", state: .upcoming)
                ]
            )
        )
        .frame(width: 220, height: 180)
    }
    .preferredColorScheme(.dark)
}

#Preview("Shared Momentum") {
    let sharedDisplay = HabitBuddyUpDisplay(
        title: "Buddy up",
        headline: nil,
        weekdaySymbols: ["M", "T", "W", "T", "F", "S", "S"],
        highlightIndex: 3,
        rows: [
            HabitBuddyUpRowDisplay(
                id: UUID(),
                name: "You",
                avatarText: "Y",
                avatarURL: nil,
                isCurrentUser: true,
                dayStates: [.completed, .empty, .completed, .pending, .empty, .empty, .empty]
            ),
            HabitBuddyUpRowDisplay(
                id: UUID(),
                name: "Alex",
                avatarText: "A",
                avatarURL: nil,
                isCurrentUser: false,
                dayStates: [.empty, .completed, .empty, .pending, .empty, .empty, .empty]
            )
        ],
        summary: "Shared momentum grows when either of you completes the habit. If neither of you does, it drops by 1."
    )

    ZStack {
        AppBackground()
        HabitMomentumView(
            display: HabitMomentumDisplay(
                momentumCount: 14,
                completionsCount: 20,
                initialMomentumCount: 13,
                initialTone: .active,
                tone: .active,
                animationStyle: .increase,
                sharedWeekDisplay: sharedDisplay,
                dayDisplays: []
            )
        )
        .padding()
    }
    .preferredColorScheme(.dark)
    .environment(AvatarStore())
    .environment(ImageCache())
}
