import SwiftUI

/// Recovered onboarding result animation from earlier flow iterations.
struct RecoveredStackingResultsView: View {
    let snapshot: RecoveredStackingSnapshot
    var onComplete: () -> Void

    var body: some View {
        StackingResultsView(stepCount: 4, onComplete: onComplete) { step in
            switch step {
            case 0:
                resultCard(
                    title: "At this pace, you’ll lose",
                    number: "\(snapshot.yearlyBrokenCommitments) days this year",
                    accentStyle: AnyShapeStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 0.35, green: 0.42, blue: 0.62),
                                Color(red: 0.26, green: 0.28, blue: 0.4)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                )
            case 1:
                resultCard(
                    title: "That’s about",
                    number: "\(snapshot.monthsMissed) months of inconsistency",
                    accentStyle: AnyShapeStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 0.35, green: 0.42, blue: 0.62),
                                Color(red: 0.26, green: 0.28, blue: 0.4)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                )
            case 2:
                resultCard(
                    title: "But here’s what’s possible",
                    number: "\(snapshot.yearsBack)+ years back",
                    accentStyle: AnyShapeStyle(Color.white)
                )
            default:
                systemCard
            }
        }
    }

    private func resultCard(title: String, number: String, accentStyle: AnyShapeStyle) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.body.weight(.medium))
                .foregroundStyle(.gray)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(number)
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(accentStyle)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 24)
    }

    private var systemCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("We built an environment for focus")
                .font(.body.weight(.medium))
                .foregroundStyle(.gray)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("No willpower required, no forcing yourself, just a system that works.")
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 24)
    }
}

struct RecoveredStackingSnapshot {
    let yearlyBrokenCommitments: Int
    let monthsMissed: Int
    let yearsBack: Int

    init(routineSatisfaction: RoutineSatisfaction?, blocker: BlockerType?) {
        let base: Int
        switch routineSatisfaction {
        case .chaotic:
            base = 280
        case .dontFit:
            base = 220
        case .inconsistent:
            base = 160
        case .solid:
            base = 100
        case .none:
            base = 180
        }

        let blockerAdjustment: Int
        switch blocker {
        case .lowEnergy:
            blockerAdjustment = 40
        case .forgetting:
            blockerAdjustment = 20
        case .losingMotivation:
            blockerAdjustment = 10
        case .busyWorkSchedule:
            blockerAdjustment = 30
        case .tooManyThings:
            blockerAdjustment = 25
        case .familyTime:
            blockerAdjustment = 30
        case .none:
            blockerAdjustment = 0
        }

        let raw = max(40, min(320, base + blockerAdjustment))
        let rounded = Int((Double(raw) / 10.0).rounded() * 10.0)

        yearlyBrokenCommitments = rounded
        monthsMissed = max(1, Int((Double(rounded) / 30.0).rounded()))
        yearsBack = max(1, Int((Double(rounded) * 40.0 / 365.0 / 3.0).rounded()))
    }
}

#Preview {
    ZStack {
        AppBackground()
        RecoveredStackingResultsView(
            snapshot: .init(
                routineSatisfaction: .inconsistent,
                blocker: .lowEnergy
            )
        ) {}
    }
}
