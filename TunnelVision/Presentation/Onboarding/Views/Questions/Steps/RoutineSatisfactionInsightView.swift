import SwiftUI

/// Interstitial pitch shown after routine satisfaction, before blocker selection.
struct RoutineSatisfactionInsightView: View {
    let routineSatisfaction: RoutineSatisfaction?
    var onContinue: () -> Void
    private let offerHighlightGradient = LinearGradient(
        colors: [
            .white,
            Color(red: 0.82, green: 0.94, blue: 1),
            Color(red: 0.52, green: 0.85, blue: 1)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
    private let motivationFadeGradient = LinearGradient(
        colors: [
            .white,
            Color(white: 0.82),
            Color(white: 0.68)
        ],
        startPoint: .leading,
        endPoint: .trailing
    )

    var body: some View {
        StackingResultsView(
            stepCount: stepCount,
            onComplete: onContinue
        ) { step in
            stepContent(for: step)
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func stepContent(for step: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let header = headerText(for: step) {
                Text(header)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            bodyTextView(for: step)
                .font(.title.weight(.bold))
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 24)
    }

    private var stepCount: Int {
        isMostlyConsistent ? 1 : 2
    }

    private var isMostlyConsistent: Bool {
        routineSatisfaction == .solid
    }

    private func headerText(for step: Int) -> String? {
        if isMostlyConsistent {
            return "Fantastic!"
        }

        switch step {
        case 0:
            return "You're not alone."
        default:
            return nil
        }
    }

    private func bodyTextView(for step: Int) -> Text {
        if isMostlyConsistent {
            return
                Text("Tunnelvision blends behavioral science and expert coaching ")
                .foregroundStyle(.white)
                + Text("to take you to the next level.")
                .foregroundStyle(offerHighlightGradient)
        }

        switch step {
        case 0:
            return
                Text("Many people struggle with habits because ")
                .foregroundStyle(.white)
                + Text("motivation fades.")
                .foregroundStyle(motivationFadeGradient)
        default:
            return
                Text("Tunnelvision blends behavioral science, lifestyle design, and expert coaching ")
                .foregroundStyle(.white)
                + Text("so your habits last.")
                .foregroundStyle(offerHighlightGradient)
        }
    }
}

#Preview {
    RoutineSatisfactionInsightView(
        routineSatisfaction: .chaotic,
        onContinue: {}
    )
}
