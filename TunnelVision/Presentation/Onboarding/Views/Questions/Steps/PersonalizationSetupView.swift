import SwiftUI

/// Minimal "calculating" loader screen with a progress bar and
/// cycling status text that scrolls vertically with blur.
struct PersonalizationSetupView: View {
    let focusAreas: Set<FocusArea>
    let screenTimeRange: ScreenTimeRange?
    var onContinue: () -> Void

    @State private var progress: CGFloat = 0
    @State private var currentStepIndex: Int = 0
    @State private var didStart = false
    @State private var didAdvance = false

    private let steps = [
        "Analysing your habits",
        "Calculating your profile",
        "Generating insights",
        "Building your plan"
    ]

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(alignment: .leading, spacing: 16) {
                rollingText
                    .frame(height: 32, alignment: .leading)
                    .clipped()

                progressBar
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task { await runSequence() }
    }

    // MARK: - Rolling Text

    private var rollingText: some View {
        ZStack(alignment: .leading) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, text in
                Text(text)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .offset(y: textOffset(for: index))
                    .opacity(index == currentStepIndex ? 1 : 0)
                    .blur(radius: index == currentStepIndex ? 0 : 6)
                    .animation(.easeInOut(duration: 0.4), value: currentStepIndex)
            }
        }
    }

    private func textOffset(for index: Int) -> CGFloat {
        if index < currentStepIndex { return -24 }
        if index > currentStepIndex { return 24 }
        return 0
    }

    // MARK: - Progress Bar

    private var progressBar: some View {
        GeometryReader { proxy in
            let width = proxy.size.width

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.12))
                    .frame(height: 6)

                Capsule()
                    .fill(Color.white)
                    .frame(width: max(12, width * progress), height: 6)
                    .animation(.easeInOut(duration: 0.6), value: progress)
            }
        }
        .frame(height: 6)
    }

    // MARK: - Sequence

    @MainActor
    private func runSequence() async {
        guard !didStart else { return }
        didStart = true

        let stepDuration: Duration = .milliseconds(900)

        for i in 0..<steps.count {
            withAnimation {
                currentStepIndex = i
            }
            progress = CGFloat(i + 1) / CGFloat(steps.count)
            try? await Task.sleep(for: stepDuration)
        }

        try? await Task.sleep(for: .milliseconds(400))

        guard !didAdvance else { return }
        didAdvance = true
        onContinue()
    }
}

// MARK: - Previews

#Preview {
    ZStack {
        FluidAuroraBackground()
        PersonalizationSetupView(
            focusAreas: [.focus],
            screenTimeRange: .fiveToSevenHours
        ) {}
        .padding(.horizontal, 20)
        .padding(.top, 108)
    }
}
