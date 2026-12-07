import SwiftUI

// MARK: - HabitProgressCard

/// A card showing progress for a habit with label and progress bar
/// - Track habits: draggable slider (iOS 26+)
/// - Schedule habits: "Scheduled in" / "Remaining" with live countdown
/// - Timer habits: remaining time with progress
/// - Completed: Shows "Completed" header with full progress bar
/// - Paused: Shows pause icon and "On break for" countdown
struct HabitProgressCard: View {
    
    // MARK: - Properties
    
    let progress: Double
    let progressLabel: String
    let kind: ProgressCardKind
    let isCompleted: Bool
    let isSkipped: Bool
    let isPaused: Bool
    let isPastUncompleted: Bool
    let breakDurationText: String
    let isMutating: Bool
    var onValueChanged: ((Int) -> Void)?
    
    // MARK: - State
    
    @State var sliderValue: Double = 0
    @State var isDragging: Bool = false
    @State var didInteract: Bool = false
    @State var hasAppearedOnce: Bool = false
    @State var currentTime: Date = Date.now
    @State var timerCountdown: TimeInterval = 0
    @State var sliderSelectionFeedbackTrigger: Int = 0
    @State var sliderCommitFeedbackTrigger: Bool = false
    
    // MARK: - Computed Properties
    
    var needsLiveTick: Bool {
        switch kind {
        case .schedule, .timer: return true
        case .track, .simple: return false
        }
    }

    var isTrackHabit: Bool {
        if case .track = kind { return true }
        return false
    }
    
    var maxValue: Int {
        if case .track(let max) = kind { return max }
        return 1
    }
    
    var currentProgressLabel: String {
        if isTrackHabit {
            let parts = progressLabel.split(separator: " ")
            let unit = parts.count > 1 ? String(parts.last!) : ""
            return "\(Int(sliderValue))/\(maxValue) \(unit)".trimmingCharacters(in: .whitespaces)
        }
        return progressLabel
    }
    
    // MARK: - Init
    
    init(
        progress: Double,
        progressLabel: String,
        kind: ProgressCardKind = .simple,
        isCompleted: Bool = false,
        isSkipped: Bool = false,
        isPaused: Bool = false,
        isPastUncompleted: Bool = false,
        breakDurationText: String = "",
        isMutating: Bool = false,
        onValueChanged: ((Int) -> Void)? = nil
    ) {
        self.progress = progress
        self.progressLabel = progressLabel
        self.kind = kind
        self.isCompleted = isCompleted
        self.isSkipped = isSkipped
        self.isPaused = isPaused
        self.isPastUncompleted = isPastUncompleted
        self.breakDurationText = breakDurationText
        self.isMutating = isMutating
        self.onValueChanged = onValueChanged
        
        // Initialize slider value for track habits
        if case .track(let max) = kind {
            self._sliderValue = State(initialValue: progress * Double(max))
        } else {
            self._sliderValue = State(initialValue: 0)
        }
        
        // Initialize timer countdown immediately
        if case .timer(let isStarted, _, let remaining, _, _) = kind, isStarted {
            self._timerCountdown = State(initialValue: remaining)
        } else {
            self._timerCountdown = State(initialValue: 0)
        }
    }
    
    // MARK: - Body
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerRow
            progressBar
            timeLabelSection
            dragHint
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            DSColors.gray12,
                            DSColors.gray09,
                            DSColors.gray07
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        // Only schedule and timer cards read the clock. Track and simple cards woke every
        // second to redraw nothing.
        .task(id: needsLiveTick) {
            guard needsLiveTick else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { break }
                currentTime = Date.now
                if case .timer(let isStarted, _, _, _, _) = kind, isStarted, timerCountdown > 0 {
                    timerCountdown = max(0, timerCountdown - 1)
                }
            }
        }
        .onChange(of: progress) { _, newValue in
            if !isDragging {
                if hasAppearedOnce {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                        sliderValue = newValue * Double(maxValue)
                    }
                } else {
                    sliderValue = newValue * Double(maxValue)
                }
            }
        }
        .onChange(of: kind) { _, newKind in
            // Reset timer countdown when kind changes (e.g., after reset + start)
            if case .timer(let isStarted, _, let remaining, _, _) = newKind {
                if isStarted {
                    timerCountdown = remaining
                } else {
                    timerCountdown = 0
                }
            }
        }
        .onAppear {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.1))
                hasAppearedOnce = true
            }
        }
    }
    
    // MARK: - Progress Bar
    
    @ViewBuilder
    private var progressBar: some View {
        if isTrackHabit && !isCompleted && !isSkipped {
            draggableProgressBar
        } else {
            staticProgressBar
        }
    }
    
    // MARK: - Time Labels
    
    @ViewBuilder
    private var timeLabelSection: some View {
        if !isSkipped {
            if case .schedule(_, _, _, let startLabel, let endLabel) = kind {
                timeLabels(start: startLabel, end: endLabel)
            } else if case .timer(let isStarted, _, _, let startLabel, let endLabel) = kind, isStarted {
                timeLabels(start: startLabel, end: endLabel)
            }
        }
    }
    
    private func timeLabels(start: String, end: String) -> some View {
        HStack {
            Text(start)
                .font(.footnote)
                .foregroundStyle(.gray)
            Spacer()
            Text(end)
                .font(.footnote)
                .foregroundStyle(.gray)
        }
    }
    
    // MARK: - Drag Hint
    
    @ViewBuilder
    private var dragHint: some View {
        if isTrackHabit && !didInteract && !isCompleted && !isSkipped {
            HStack(spacing: 6) {
                Image(systemName: "chevron.forward.2")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.gray)
                    .symbolEffect(.wiggle.byLayer, options: .repeat(.periodic(delay: 6.0)))
                Text("Drag to set progress")
                    .font(.footnote)
                    .foregroundStyle(.gray)
            }
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.2), value: didInteract)
        }
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 16) {
        HabitProgressCard(
            progress: 1.0,
            progressLabel: "",
            kind: .timer(isStarted: true, totalSeconds: 1800, remainingSeconds: 0, startLabel: "09:00", endLabel: "09:30"),
            isCompleted: true
        )
        
        HabitProgressCard(progress: 0.5, progressLabel: "50%")
        
        HabitProgressCard(
            progress: 0.5,
            progressLabel: "4/8 glasses",
            kind: .track(maxValue: 8)
        )
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
