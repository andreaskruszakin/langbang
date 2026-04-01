import SwiftUI

/// Post-questions setup screen that personalizes the first focus plan.
struct PersonalizationSetupView: View {
    let focusAreas: Set<FocusArea>
    let blockers: Set<BlockerType>
    var onContinue: () -> Void

    @State private var completedCount = 0
    @State private var didStartProcessing = false
    @State private var didAutoAdvance = false

    private let steps: [String]

    init(
        focusAreas: Set<FocusArea>,
        blockers: Set<BlockerType>,
        onContinue: @escaping () -> Void
    ) {
        self.focusAreas = focusAreas
        self.blockers = blockers
        self.onContinue = onContinue

        let primaryFocus = focusAreas.first?.title.lowercased() ?? "focus"
        let blockerTopic = blockers.first?.title.lowercased() ?? "distractions"
        self.steps = [
            "Shaping your \(primaryFocus) plan",
            "Reducing friction from \(blockerTopic)",
            "Preparing your first focus session"
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer().frame(height: 8)

            header

            VStack(spacing: 12) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, title in
                    progressRow(title: title, index: index)
                }
            }
            .padding(.top, 8)

            Spacer()
        }
        .task {
            await runSetupSequenceIfNeeded()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Building your personal plan...")
                .font(.title.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func progressRow(title: String, index: Int) -> some View {
        let status = statusForStep(index)

        return HStack(spacing: 12) {
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(status.textColor)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)

            Spacer(minLength: 8)

            trailingIndicator(status)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .background(
            RoundedRectangle(cornerRadius: DSDimensions.cornerRadiusMd, style: .continuous)
                .fill(status.backgroundColor)
                .overlay {
                    RoundedRectangle(cornerRadius: DSDimensions.cornerRadiusMd, style: .continuous)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                }
        )
    }

    @ViewBuilder
    private func trailingIndicator(_ status: PersonalizationStepStatus) -> some View {
        switch status {
        case .completed:
            Image(systemName: "checkmark")
                .font(.headline.weight(.bold))
                .foregroundStyle(Color.white.opacity(0.92))
        case .inProgress:
            ProgressView()
                .progressViewStyle(.circular)
                .tint(Color.white.opacity(0.92))
                .scaleEffect(0.9)
        case .pending:
            Circle()
                .stroke(Color.white.opacity(0.25), lineWidth: 1.5)
                .frame(width: 18, height: 18)
        }
    }

    private func statusForStep(_ index: Int) -> PersonalizationStepStatus {
        if completedCount > index {
            return .completed
        }

        if completedCount == index, completedCount < steps.count {
            return .inProgress
        }

        return .pending
    }

    @MainActor
    private func runSetupSequenceIfNeeded() async {
        guard !didStartProcessing else { return }
        didStartProcessing = true

        let delays: [Duration] = [.milliseconds(800), .milliseconds(900), .milliseconds(850)]
        for (index, delay) in delays.enumerated() {
            try? await Task.sleep(for: delay)
            withAnimation(.easeInOut(duration: 0.25)) {
                completedCount = index + 1
            }
        }

        try? await Task.sleep(for: .milliseconds(450))
        guard !didAutoAdvance else { return }
        didAutoAdvance = true
        withAnimation(.easeInOut(duration: 0.25)) {
            onContinue()
        }
    }
}

private enum PersonalizationStepStatus {
    case pending
    case inProgress
    case completed

    var textColor: Color {
        switch self {
        case .completed, .inProgress:
            return Color.white.opacity(0.92)
        case .pending:
            return Color.white.opacity(0.45)
        }
    }

    var backgroundColor: Color {
        switch self {
        case .completed:
            return Color.white.opacity(0.14)
        case .inProgress:
            return Color.white.opacity(0.1)
        case .pending:
            return Color.white.opacity(0.06)
        }
    }
}

#Preview {
    ZStack {
        FluidAuroraBackground()
        PersonalizationSetupView(
            focusAreas: [.focus],
            blockers: [.forgetting]
        ) {}
        .padding(.horizontal, 20)
        .padding(.top, 108)
    }
}
