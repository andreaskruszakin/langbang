import SwiftUI

// MARK: - Header Extension

/// Extension containing header row logic and schedule/timer state calculations
extension HabitProgressCard {
    
    // MARK: - Header Row
    
    @ViewBuilder
    var headerRow: some View {
        if isSkipped {
            skippedHeader
        } else if isPastUncompleted {
            pastUncompletedHeader
        } else if isPaused && (kind.isSchedule || kind.isTimer) {
            pausedHeader
        } else if isCompleted && (kind.isSchedule || kind.isTimer) {
            completedHeader
        } else {
            kindSpecificHeader
        }
    }
    
    // MARK: - State Headers
    
    private var skippedHeader: some View {
        HStack {
            Image(systemName: "forward.fill")
                .font(.subheadline)
                .foregroundStyle(.orange)
            Text("Skipped")
                .font(.headline)
                .foregroundStyle(.orange)
            Spacer()
        }
    }
    
    private var pastUncompletedHeader: some View {
        HStack {
            Text("Not completed")
                .font(.headline)
                .foregroundStyle(.white.opacity(0.6))
            
            Spacer()
            
            // Show the planned time/duration for context
            Text(pastUncompletedContextLabel)
                .font(.headline)
                .foregroundStyle(.white.opacity(0.6))
                .monospacedDigit()
        }
    }
    
    /// Context label for past uncompleted habits (duration or schedule time)
    private var pastUncompletedContextLabel: String {
        switch kind {
        case .timer(_, let totalSeconds, _, _, _):
            return formatHMS(Int(totalSeconds))
        case .schedule(_, _, _, let startLabel, let endLabel):
            return "\(startLabel) – \(endLabel)"
        case .track(let maxValue):
            return "0/\(maxValue)"
        case .simple:
            return ""
        }
    }
    
    private var pausedHeader: some View {
        HStack {
            Image(systemName: "pause.fill")
                .font(.headline)
                .foregroundStyle(.white)
            Text("On a Break")
                .font(.headline)
                .foregroundStyle(.white)
            
            Spacer()
            
            Text(breakDurationText.isEmpty ? "00:00" : breakDurationText)
                .font(.headline)
                .foregroundStyle(.white)
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.spring(response: 0.3), value: breakDurationText)
        }
    }
    
    private var completedHeader: some View {
        HStack {
            Text("Completed")
                .font(.headline)
                .foregroundStyle(.white)
            Spacer()
        }
    }
    
    // MARK: - Kind-Specific Headers
    
    @ViewBuilder
    private var kindSpecificHeader: some View {
        switch kind {
        case .schedule(let isStarted, let startTime, let endTime, _, _):
            scheduleHeader(isStarted: isStarted, startTime: startTime, endTime: endTime)
            
        case .timer(let isStarted, let totalSeconds, _, _, _):
            timerHeader(isStarted: isStarted, totalSeconds: totalSeconds)
            
        case .track:
            trackHeader
            
        case .simple:
            simpleHeader
        }
    }
    
    private func scheduleHeader(isStarted: Bool, startTime: Date, endTime: Date) -> some View {
        let (isInWindow, countdownSeconds) = scheduleState(start: startTime, end: endTime)
        let showRemaining = isStarted && isInWindow
        
        return HStack {
            Text(showRemaining ? "Remaining" : "Scheduled in")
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
    }
    
    private func timerHeader(isStarted: Bool, totalSeconds: TimeInterval) -> some View {
        HStack {
            Text(isStarted ? "Remaining" : "Duration")
                .font(.headline)
                .foregroundStyle(.white)
            
            Spacer()
            
            Text(formatHMS(Int(isStarted ? timerCountdown : totalSeconds)))
                .font(.headline)
                .foregroundStyle(.white)
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.spring(response: 0.3), value: Int(timerCountdown))
        }
    }
    
    private var trackHeader: some View {
        HStack {
            Text(isCompleted ? "Completed" : "Progress")
                .font(.headline)
                .foregroundStyle(.white)
            
            Spacer()
            
            Text(currentProgressLabel)
                .font(.headline)
                .foregroundStyle(.white)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.3), value: Int(sliderValue))
        }
    }
    
    private var simpleHeader: some View {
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
    
    // MARK: - Schedule State Calculation
    
    /// Returns (isInWindow, countdownSeconds) based on current time
    func scheduleState(start: Date, end: Date) -> (Bool, Int) {
        if currentTime < start {
            let diff = Int(start.timeIntervalSince(currentTime))
            return (false, max(0, diff))
        } else if currentTime <= end {
            let diff = Int(end.timeIntervalSince(currentTime))
            return (true, max(0, diff))
        } else {
            return (true, 0)
        }
    }
    
    /// Computed progress fraction for schedule based on current time
    func scheduleProgressFraction(start: Date, end: Date) -> Double {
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
    func formatHMS(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
}
