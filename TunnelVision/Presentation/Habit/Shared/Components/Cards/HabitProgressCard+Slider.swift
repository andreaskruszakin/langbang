import SwiftUI

// MARK: - Slider Extension

/// Extension containing draggable slider components for track habits
extension HabitProgressCard {
    
    // MARK: - Slider Constants
    
    static let normalHeight: CGFloat = 8
    static let pressedHeight: CGFloat = 24
    
    var currentHeight: CGFloat {
        isDragging ? Self.pressedHeight : Self.normalHeight
    }
    
    // MARK: - Draggable Progress Bar
    
    @ViewBuilder
    var draggableProgressBar: some View {
        if #available(iOS 26.0, *) {
            modernSlider
        } else {
            draggableProgressBarFallback
        }
    }
    
    // MARK: - iOS 26+ Slider
    
    @available(iOS 26.0, *)
    private var modernSlider: some View {
        ZStack {
            Slider(value: $sliderValue, in: 0...Double(maxValue), step: 1) { editing in
                withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                    isDragging = editing
                }
                if !editing {
                    sliderCommitFeedbackTrigger.toggle()
                    onValueChanged?(Int(sliderValue))
                    didInteract = true
                }
            }
            .sliderThumbVisibility(.hidden)
            .tint(.white)
            .sensoryFeedback(.selection, trigger: Int(sliderValue))
            .sensoryFeedback(.impact(weight: .light), trigger: sliderCommitFeedbackTrigger)
        }
        .frame(height: currentHeight)
        .clipShape(Capsule())
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isDragging)
    }
    
    // MARK: - Fallback Slider (iOS < 26)
    
    var draggableProgressBarFallback: some View {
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
            .gesture(dragGesture(in: geo))
        }
        .frame(height: currentHeight)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isDragging)
        .sensoryFeedback(.selection, trigger: sliderSelectionFeedbackTrigger)
        .sensoryFeedback(.impact(weight: .light), trigger: sliderCommitFeedbackTrigger)
    }
    
    // MARK: - Drag Gesture
    
    private func dragGesture(in geo: GeometryProxy) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !isDragging {
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                        isDragging = true
                    }
                }
                let newValue = min(max(0, value.location.x / geo.size.width), 1.0) * Double(maxValue)
                let stepped = round(newValue)
                if stepped != sliderValue {
                    sliderValue = stepped
                    sliderSelectionFeedbackTrigger = Int(stepped)
                }
            }
            .onEnded { _ in
                withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                    isDragging = false
                }
                sliderCommitFeedbackTrigger.toggle()
                onValueChanged?(Int(sliderValue))
                didInteract = true
            }
    }
    
    // MARK: - Static Progress Bar
    
    var staticProgressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                // Background track
                Capsule()
                    .fill(isSkipped ? Color.orange.opacity(0.3) : Color.white.opacity(0.2))
                    .frame(height: 8)
                
                // Progress fill
                Capsule()
                    .fill(progressBarFillColor)
                    .frame(width: max(0, geo.size.width * CGFloat(effectiveProgress)), height: 8)
                    .animation(hasAppearedOnce ? .spring(response: 0.3, dampingFraction: 0.8) : .none, value: effectiveProgress)
            }
            .clipShape(Capsule())
        }
        .frame(height: 8)
    }
    
    // MARK: - Progress Calculations
    
    /// Computed progress for the static bar (uses live countdown for schedule/timer)
    var effectiveProgress: Double {
        if isSkipped { return 0.0 }
        if isPastUncompleted { return 0.0 }  // Past uncompleted habits show empty bar
        if isCompleted && (kind.isSchedule || kind.isTimer) { return 1.0 }
        
        if case .schedule(let isStarted, let start, let end, _, _) = kind {
            return isStarted ? HabitTimeLogic.scheduleProgressFraction(currentTime: currentTime, start: start, end: end) : 0.0
        }
        
        if case .timer(let isStarted, let total, _, _, _) = kind {
            if !isStarted {
                return 0.0  // Unstarted timer (including reset habits) shows empty bar
            }
            if total > 0 {
                let elapsed = total - timerCountdown
                return max(0, min(1, elapsed / total))
            }
            return 0.0
        }
        
        return progress
    }
    
    /// Progress bar fill color - orange for skipped, white for normal
    var progressBarFillColor: Color {
        isSkipped ? .orange : .white
    }
}
