import SwiftUI

// MARK: - Habit Kind for Progress Card

enum ProgressCardKind: Equatable {
    case track(maxValue: Int)
    /// Schedule habit with start/end times for live countdown
    /// - Parameters:
    ///   - startTime: Schedule start time (e.g., Date for 09:00 today)
    ///   - endTime: Schedule end time (e.g., Date for 21:00 today)
    ///   - startLabel: Display label for start (e.g., "09:00")
    ///   - endLabel: Display label for end (e.g., "21:00")
    case schedule(startTime: Date, endTime: Date, startLabel: String, endLabel: String)
    /// Timer habit with duration and optional live countdown
    /// - Parameters:
    ///   - isStarted: Whether the timer has been started
    ///   - totalSeconds: Total duration of the timer
    ///   - remainingSeconds: Remaining time (only valid when started)
    ///   - startLabel: Start time label (e.g., "15:23") - only shown when started
    ///   - endLabel: End time label (e.g., "15:53") - only shown when started
    case timer(isStarted: Bool, totalSeconds: TimeInterval, remainingSeconds: TimeInterval, startLabel: String, endLabel: String)
    case simple // Just progress bar with label
    
    var isSchedule: Bool {
        if case .schedule = self { return true }
        return false
    }
    
    var isTimer: Bool {
        if case .timer = self { return true }
        return false
    }
}

/// A card showing progress for a habit with label and progress bar
/// - Track habits: draggable slider (iOS 26+)
/// - Schedule habits: "Scheduled in" / "Remaining" with live countdown
/// - Timer habits: remaining time with progress
/// - Completed: Shows "Completed" header with full progress bar
/// - Paused: Shows pause icon and "On break for" countdown
struct HabitProgressCard: View {
    let progress: Double // 0…1
    let progressLabel: String // e.g., "1/2 l" or fallback
    let kind: ProgressCardKind
    let isCompleted: Bool // Shows "Completed" state for timer/schedule
    let isSkipped: Bool // Shows "Skipped" state
    let isPaused: Bool // Shows "On break for" state
    let breakDurationText: String // e.g., "05:23" when on break
    let isMutating: Bool // Prevents syncing slider during backend write
    var onValueChanged: ((Int) -> Void)?
    
    @State private var sliderValue: Double = 0
    @State private var isDragging: Bool = false
    @State private var didShowHint: Bool = false
    @State private var isHintPulsing: Bool = false
    @State private var didInteract: Bool = false
    
    // Live countdown state (for schedule/timer)
    @State private var currentTime: Date = Date()
    @State private var timerCountdown: TimeInterval = 0 // Local countdown for timer habits
    
    // Timer for live countdown
    private let countdownTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    
    // Convenience computed properties
    private var isTrackHabit: Bool {
        if case .track = kind { return true }
        return false
    }
    
    private var maxValue: Int {
        if case .track(let max) = kind { return max }
        return 1
    }
    
    init(
        progress: Double,
        progressLabel: String,
        kind: ProgressCardKind = .simple,
        isCompleted: Bool = false,
        isSkipped: Bool = false,
        isPaused: Bool = false,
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
        self.breakDurationText = breakDurationText
        self.isMutating = isMutating
        self.onValueChanged = onValueChanged
        
        // Initialize slider value for track habits
        if case .track(let max) = kind {
            self._sliderValue = State(initialValue: progress * Double(max))
        } else {
            self._sliderValue = State(initialValue: 0)
        }
        
        // Initialize timer countdown immediately (avoids flash of wrong progress)
        if case .timer(let isStarted, _, let remaining, _, _) = kind, isStarted {
            self._timerCountdown = State(initialValue: remaining)
        } else {
            self._timerCountdown = State(initialValue: 0)
        }
    }
    
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header row - varies by kind
            headerRow
            
            // Progress bar
            progressBar
            
            // Time labels for schedule/timer (below progress bar)
            if case .schedule(_, _, let startLabel, let endLabel) = kind {
                timeLabels(start: startLabel, end: endLabel)
            } else if case .timer(let isStarted, _, _, let startLabel, let endLabel) = kind, isStarted {
                // Only show time labels for timer when started
                timeLabels(start: startLabel, end: endLabel)
            }
            
            // Drag hint for track habits (hide when completed or skipped)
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
        .padding(16)
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onReceive(countdownTimer) { _ in
            // Update current time every second for live countdown (schedule)
            currentTime = Date()
            
            // Decrement timer countdown if timer is started and has time remaining
            if case .timer(let isStarted, _, _, _, _) = kind, isStarted, timerCountdown > 0 {
                timerCountdown = max(0, timerCountdown - 1)
            }
        }
        .onChange(of: progress) { _, newValue in
            // Sync external progress changes when not dragging and not mutating
            if !isDragging && !isMutating {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    sliderValue = newValue * Double(maxValue)
                }
            }
        }
        .task {
            // One-time hint pulse for track habits
            guard isTrackHabit, !didShowHint else { return }
            didShowHint = true
            isHintPulsing = true
            try? await Task.sleep(nanoseconds: 220_000_000)
            withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                isHintPulsing = false
            }
        }
    }
    
    // MARK: - Header Row
    
    @ViewBuilder
    private var headerRow: some View {
        // Paused/Break state - show "On a Break" with break duration
        if isPaused && (kind.isSchedule || kind.isTimer) {
            HStack {
                Image(systemName: "pause.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text("On a Break")
                    .font(.headline)
                    .foregroundStyle(.white)
                
                Spacer()
                
                // Show break duration (how long they've been on break)
                Text(breakDurationText.isEmpty ? "00:00" : breakDurationText)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.spring(response: 0.3), value: breakDurationText)
            }
        }
        // Completed state - just show "Completed", no countdown
        else if isCompleted && (kind.isSchedule || kind.isTimer) {
            HStack {
                Text("Completed")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
            }
        } else {
            switch kind {
            case .schedule(let startTime, let endTime, _, _):
                let (isActive, countdownSeconds) = scheduleState(start: startTime, end: endTime)
                HStack {
                    Text(isActive ? "Remaining" : "Scheduled in")
                        .font(.headline)
                        .foregroundStyle(.white)
                    
                    Spacer()
                    
                    Text(formatHMS(countdownSeconds))
                        .font(.headline)
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.spring(response: 0.3), value: countdownSeconds)
                }
                
            case .timer(let isStarted, let totalSeconds, _, _, _):
                // Timer: "Duration" before start, "Remaining" with live countdown after start
                HStack {
                    Text(isStarted ? "Remaining" : "Duration")
                        .font(.headline)
                        .foregroundStyle(.white)
                    
                    Spacer()
                    
                    // Show live countdown when started, total duration when not started
                    Text(formatHMS(Int(isStarted ? timerCountdown : totalSeconds)))
                        .font(.headline)
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.spring(response: 0.3), value: Int(timerCountdown))
                }
            
        case .track:
            HStack {
                Text(isSkipped ? "Skipped" : "Progress")
                    .font(.headline)
                    .foregroundStyle(.white)
                
                Spacer()
                
                Text(currentProgressLabel)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                    .animation(.spring(response: 0.3), value: Int(sliderValue))
            }
            
        case .simple:
            HStack {
                Text("Progress")
                    .font(.headline)
                    .foregroundStyle(.white)
                
                Spacer()
                
                Text(progressLabel)
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            }
        }
    }
    
    // MARK: - Schedule State (computed from currentTime)
    
    /// Returns (isActive, countdownSeconds) based on current time
    private func scheduleState(start: Date, end: Date) -> (Bool, Int) {
        if currentTime < start {
            // Before schedule: countdown to start
            let diff = Int(start.timeIntervalSince(currentTime))
            return (false, max(0, diff))
        } else if currentTime <= end {
            // During schedule: countdown to end
            let diff = Int(end.timeIntervalSince(currentTime))
            return (true, max(0, diff))
        } else {
            // After schedule ended
            return (true, 0)
        }
    }
    
    /// Computed progress fraction for schedule based on current time
    private func scheduleProgressFraction(start: Date, end: Date) -> Double {
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        
        if currentTime < start {
            return 0
        } else if currentTime <= end {
            let elapsed = currentTime.timeIntervalSince(start)
            return max(0, min(1, elapsed / total))
        } else {
            return 1
        }
    }
    
    /// Format seconds as HH:MM:SS
    private func formatHMS(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
    
    // MARK: - Time Labels (for schedule/timer)
    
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
    
    // MARK: - Progress Bar
    
    @ViewBuilder
    private var progressBar: some View {
        if isTrackHabit {
            draggableProgressBar
        } else {
            staticProgressBar
        }
    }
    
    // MARK: - Progress Label (for track)
    
    private var currentProgressLabel: String {
        if isTrackHabit {
            // Extract unit from progressLabel (e.g., "1/2 l" -> "l")
            let parts = progressLabel.split(separator: " ")
            let unit = parts.count > 1 ? String(parts.last!) : ""
            return "\(Int(sliderValue))/\(maxValue) \(unit)".trimmingCharacters(in: .whitespaces)
        }
        return progressLabel
    }
    
    // MARK: - Static Progress Bar (for timer/schedule)
    
    /// Computed progress for the static bar (uses live countdown for schedule/timer)
    private var effectiveProgress: Double {
        // Completed state - always 100%
        if isCompleted && (kind.isSchedule || kind.isTimer) {
            return 1.0
        }
        if case .schedule(let start, let end, _, _) = kind {
            return scheduleProgressFraction(start: start, end: end)
        }
        // For timer, calculate progress from live countdown
        if case .timer(let isStarted, let total, _, _, _) = kind, isStarted, total > 0 {
            let elapsed = total - timerCountdown
            return max(0, min(1, elapsed / total))
        }
        return progress
    }
    
    private var staticProgressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                // Background track
                Capsule()
                    .fill(Color.white.opacity(0.2))
                    .frame(height: 8)
                
                // Progress fill - rounded Capsule, clipped to track bounds
                Capsule()
                    .fill(Color.white)
                    .frame(width: max(0, geo.size.width * CGFloat(effectiveProgress)), height: 8)
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: effectiveProgress)
            }
            .clipShape(Capsule()) // Clips the fill to stay within track
        }
        .frame(height: 8)
    }
    
    // MARK: - Draggable Progress Bar (for track habits)
    
    /// Height of the slider - animates between small and large on press
    private let normalHeight: CGFloat = 8
    private let pressedHeight: CGFloat = 24  // 3x when pressed
    
    private var currentHeight: CGFloat {
        if isDragging { return pressedHeight }
        if isHintPulsing { return pressedHeight }
        return normalHeight
    }
    
    @ViewBuilder
    private var draggableProgressBar: some View {
        if #available(iOS 26.0, *) {
            // iOS 26+ draggable slider with hidden thumb (like iOS volume slider)
            ZStack {
                Slider(value: $sliderValue, in: 0...Double(maxValue), step: 1) { editing in
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                        isDragging = editing
                    }
                    if !editing {
                        // Haptic feedback on drag end
                        let generator = UIImpactFeedbackGenerator(style: .light)
                        generator.impactOccurred()
                        
                        // Notify value change
                        onValueChanged?(Int(sliderValue))
                    didInteract = true
                    }
                }
                .sliderThumbVisibility(.hidden)
                .tint(.white)
                .sensoryFeedback(.selection, trigger: Int(sliderValue))
            }
            .frame(height: currentHeight)
            .clipShape(Capsule())
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isDragging)
        } else {
            // Fallback for older iOS: custom draggable gesture
            draggableProgressBarFallback
        }
    }
    
    // Fallback draggable progress bar for iOS < 26
    private var draggableProgressBarFallback: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                // Background track
                Capsule()
                    .fill(Color.white.opacity(0.2))
                
                // Progress fill
                Capsule()
                    .fill(Color.white)
                    .frame(width: max(0, geo.size.width * (sliderValue / Double(maxValue))))
            }
            .frame(height: currentHeight)
            .clipShape(Capsule())
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isDragging)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !isDragging {
                            // First touch - trigger height animation
                            withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                                isDragging = true
                            }
                        }
                        let newValue = min(max(0, value.location.x / geo.size.width), 1.0) * Double(maxValue)
                        let stepped = round(newValue)
                        if stepped != sliderValue {
                            // Haptic on step change
                            let generator = UISelectionFeedbackGenerator()
                            generator.selectionChanged()
                            sliderValue = stepped
                        }
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                            isDragging = false
                        }
                        // Final haptic
                        let generator = UIImpactFeedbackGenerator(style: .light)
                        generator.impactOccurred()
                        onValueChanged?(Int(sliderValue))
                        didInteract = true
                    }
            )
        }
        .frame(height: currentHeight)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isDragging)
    }
}

#Preview {
    VStack(spacing: 16) {
        // Completed timer
        HabitProgressCard(
            progress: 1.0,
            progressLabel: "",
            kind: .timer(isStarted: true, totalSeconds: 1800, remainingSeconds: 0, startLabel: "09:00", endLabel: "09:30"),
            isCompleted: true
        )
        
        // Simple progress
        HabitProgressCard(progress: 0.5, progressLabel: "50%")
    }
    .padding()
    .background(Color.black)
    .preferredColorScheme(.dark)
}
