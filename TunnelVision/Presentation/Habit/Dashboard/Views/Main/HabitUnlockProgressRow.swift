import SwiftUI

// MARK: - Reward Row

struct HabitUnlockProgressRow: View {
    let progress: HabitsViewModel.MainCardRewardProgress
    let now: Date

    private var isOnCooldown: Bool {
        progress.isOnCooldown(asOf: now)
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: isOnCooldown ? 6 : 10) {
            if isOnCooldown {
                Text("Next card available in")
                    .font(.system(.callout, weight: .medium))
                    .foregroundStyle(.gray)

                Text(progress.countdownText(asOf: now))
                    .font(.system(size: 18, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.62))
                    .monospacedDigit()
            } else {
                Text("Unlock a New Card")
                    .font(.system(.subheadline, weight: .bold))
                    .foregroundStyle(.white.opacity(0.9))

                RewardProgressBar(progress: progress)

                // What the bar counts, read off `RewardCardProgressLogic`: each habit finished
                // today adds to it, and a full bar opens a quote card.
                Text("Finishing habits fills this bar. A full bar opens a new quote card.")
                    .font(.system(.footnote, weight: .regular))
                    .foregroundStyle(.gray)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .leading)
        .glassCard(cornerRadius: HabitRowTokens.cornerRadius)
        .animation(.smooth, value: progress.currentValue)
        .animation(.smooth, value: progress.cooldownUntil)
    }
}

// MARK: - Progress Bar

private struct RewardProgressBar: View {
    let progress: HabitsViewModel.MainCardRewardProgress
    private let contentInset: CGFloat = 3

    var body: some View {
        GeometryReader { proxy in
            let availableWidth = max(0, proxy.size.width - (contentInset * 2))
            let fillWidth = availableWidth * progress.progressFraction

            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(.white.opacity(0.03))
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(.white.opacity(0.12), lineWidth: 2)
                    )

                if fillWidth > 0.5 {
                    Capsule(style: .continuous)
                        .fill(.white.opacity(0.88))
                        .frame(width: fillWidth)
                        .padding(contentInset)
                        .shadow(
                            color: .white.opacity(progress.currentValue > 0 ? 0.25 : 0),
                            radius: 10
                        )
                }

                Text("\(progress.currentValue) / \(progress.goalValue)")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity, alignment: .center)
                    .blendMode(.difference)
            }
        }
        .frame(height: 26)
        .animation(.smooth, value: progress.currentValue)
    }
}

// MARK: - Preview

private struct HabitUnlockProgressRowPreview: View {
    @State private var currentValue = 10

    var body: some View {
        VStack(spacing: 16) {
            HabitUnlockProgressRow(
                progress: .init(
                    currentValue: currentValue,
                    goalValue: 20,
                    cooldownUntil: nil
                ),
                now: Date.now
            )

            HabitUnlockProgressRow(
                progress: .init(
                    currentValue: 0,
                    goalValue: 20,
                    cooldownUntil: Date.now.addingTimeInterval(7 * 60 * 60 + 8 * 60 + 3)
                ),
                now: Date.now
            )

            Button("Pulse Preview") {
                currentValue = min(20, currentValue + 5)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(16)
        .appBackground()
    }
}

#Preview("Reward Row") {
    HabitUnlockProgressRowPreview()
        .preferredColorScheme(.dark)
}
