import SwiftUI
import Combine

// MARK: - HabitRowNowView (orchestrator)
// Slim container that composes subviews and manages interaction + celebration

struct HabitRowNowView: View {
    let item: HabitInstance
    var showRecurrenceLabel: Bool = true
    var showNowHeader: Bool = true
    /// Day-streak value (consecutive days with at least one completed habit)
    /// as of the currently selected date. Provided by `HabitsViewModel`.
    var streakCount: Int?
    var onTrackProgressCommit: ((UUID, Double) -> Void)? = nil
    var onComplete: ((UUID) -> Void)? = nil
    var onOpenDetail: (() -> Void)? = nil
    /// Whether viewing a past day - affects completion behavior
    var isPastDay: Bool = false

    @State private var mainCardHeight: CGFloat = 72 // Default height to prevent layout jump
    @State private var mainCardWidth: CGFloat = 0
    @State private var isDragging: Bool = false
    @State private var dragProgress: CGFloat? = nil
    @State private var dragStartRatio: CGFloat = 0
    @Namespace private var glassNS
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    @State private var nowTick: Date = Date()
    @State private var breakStartTime: Date? = nil

    var body: some View {
        ZStack {
            // Main row content (cards)
            rowContent
        }
        // Ensure proper rendering for context menu preview (prevents clipping)
        .compositingGroup()
        // Ticking for timer/schedule habits; keeps countdown and background progress in sync
        // SKIP timer updates for past days - state should be determined immediately
        .onReceive(timer) { now in
            guard !isPastDay else { return } // No live updates for past days
            
            nowTick = now
            
            // Check for break state updates (live countdown in list)
            breakStartTime = HabitBreakStateReader.breakStartTime(habitId: item.id)
            
            // Update for timer habits with active countdown
            if hasTimeCountdown, item.startAt != nil {
                if timerRemaining(at: now) <= 0 {
                    startCompletionIfPossible()
                }
            }
        }
        .onChange(of: item.id) { _, _ in
            // Reset measurement when identity changes to avoid stale heights after reload/cold launch.
            mainCardHeight = 72
            mainCardWidth = 0
            // Re-check break state for new item (only for current day)
            if !isPastDay {
                breakStartTime = HabitBreakStateReader.breakStartTime(habitId: item.id)
            }
        }
        .onAppear {
            nowTick = Date()
            // Only check break state for current day (not past days)
            if !isPastDay {
                breakStartTime = HabitBreakStateReader.breakStartTime(habitId: item.id)
            }
        }
    }

    // Extracted row content so we can attach overlays to the same layout bounds
    private var rowContent: some View {
        HStack(alignment: .top, spacing: 8) {
            trackAwareMainCard
                .contentShape(.rect(cornerRadius: 16))
                .onTapGesture { onOpenDetail?() }
                .layoutPriority(1) // Ensure main card takes available space

            HabitRowNowTrailingCard(
                isTrackType: isTrackType,
                isDragging: isDragging,
                liveTrackCountText: liveTrackCountText,
                mainCardHeight: mainCardHeight,
                onTap: { startCompletionIfPossible() }
            )
            .fixedSize() // Trailing card should not grow beyond its intrinsic size
        }
        .frame(minHeight: 72) // Ensure stable minimum height on cold launch
    }

    private var effectiveProgress: CGFloat {
        // For past days, use final progress ratio (no live updates)
        if isPastDay {
            // Completed habits show 100%, others show their final recorded progress
            if item.completed {
                return 1.0
            }
            return CGFloat(item.progress.ratio)
        }
        
        switch item.progress {
        case .time:
            return CGFloat(timerProgress(at: nowTick))
        case .reps:
            return dragProgress ?? CGFloat(item.progress.ratio)
        }
    }

    private var isTrackType: Bool { item.type == .track }

    @ViewBuilder
    private var trackAwareMainCard: some View {
        HabitRowNowMainCard(
            item: item,
            showNowHeader: showNowHeader,
            isDragging: isDragging,
            effectiveProgress: effectiveProgress,
            mainCardHeight: $mainCardHeight,
            mainCardWidth: $mainCardWidth,
            // Slider interaction callbacks
            sliderTotalSteps: sliderTotalSteps,
            isSliderDisabled: isSliderDisabled,
            onSliderTapToJump: handleSliderTapToJump,
            onSliderDragStart: handleSliderDragStart,
            onSliderDragChange: handleSliderDragChange,
            onSliderDragEnd: handleSliderDragEnd,
            headerNow: { headerNow }
        )
    }
    private var hasTimeCountdown: Bool {
        if case .time = item.progress { return true }
        return false
    }

    private var liveTrackCountText: String {
        guard case .reps(let done, let total) = item.progress else { return "" }
        let currentRatio: CGFloat = dragProgress ?? CGFloat(item.progress.ratio)
        let value = isDragging ? max(0, min(total, Int(round(currentRatio * CGFloat(total))))) : done
        return "\(value)/\(total)"
    }

    // MARK: - Timer helpers
    private func timerRemaining(at now: Date) -> TimeInterval {
        guard case .time(let total, _) = item.progress, total > 0 else { return 0 }
        guard let start = item.startAt else { return total } // Not started = full time remaining
        let endAt = start.addingTimeInterval(total)
        return max(0, endAt.timeIntervalSince(now))
    }

    private func timerProgress(at now: Date) -> Double {
        guard case .time(let total, _) = item.progress, total > 0 else { return item.progress.ratio }
        let rem = timerRemaining(at: now)
        return min(1, max(0, (total - rem) / total))
    }

    // MARK: - Slider Callbacks (used by HabitRowNowProgressBackground)
    private func handleSliderTapToJump(_ ratio: CGFloat) {
        guard item.type == .track else { return }
        let snapped = snapRatio(ratio)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            dragProgress = snapped
        }
        onTrackProgressCommit?(item.id, Double(snapped))
        if snapped >= 0.999 { startCompletionIfPossible() }
    }
    
    private func handleSliderDragStart() {
        guard item.type == .track else { return }
        dragStartRatio = effectiveProgress
        isDragging = true
        dragProgress = dragStartRatio
    }
    
    private func handleSliderDragChange(_ ratio: CGFloat) {
        guard item.type == .track else { return }
        // Smooth towards target like native slider
        let current = dragProgress ?? dragStartRatio
        let alpha: CGFloat = 0.25
        let smoothed = current + (ratio - current) * alpha
        withAnimation(.interactiveSpring(response: 0.2, dampingFraction: 0.85)) {
            dragProgress = smoothed
        }
        if smoothed >= 0.999 { startCompletionIfPossible() }
    }
    
    private func handleSliderDragEnd(_ ratio: CGFloat) {
        guard item.type == .track else { return }
        let snapped = snapRatio(ratio)
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            dragProgress = snapped
            isDragging = false
        }
        onTrackProgressCommit?(item.id, Double(snapped))
        if snapped >= 0.999 { startCompletionIfPossible() }
    }
    
    /// Whether the slider should be disabled (1/1 habits).
    private var isSliderDisabled: Bool {
        guard case .reps(_, let total) = item.progress else { return true }
        return total <= 1
    }
    
    /// Total steps for the slider (used for haptics).
    private var sliderTotalSteps: Int {
        guard case .reps(_, let total) = item.progress else { return 1 }
        return total
    }

    private func snapRatio(_ r: CGFloat) -> CGFloat {
        if case .reps(_, let total) = item.progress, total > 0 {
            let step = 1.0 / CGFloat(total)
            return (r / step).rounded() * step
        }
        return r
    }

    // MARK: - Subviews
    
    /// Header view using extension helpers
    private var headerNow: some View {
        makeHeaderNow(
            item: item,
            breakStartTime: breakStartTime,
            nowTick: nowTick,
            showRecurrenceLabel: showRecurrenceLabel,
            dragProgress: dragProgress
        )
    }

    private func startCompletionIfPossible() {
        // For past days, complete immediately without celebration animation
        if isPastDay {
            onComplete?(item.id)
            return
        }
        onComplete?(item.id)
    }
}
#Preview {
    // Give the preview a dark backdrop so the glass reads correctly
    VStack(spacing: 20) {
        ZStack {
            Color.black.ignoresSafeArea()
            HabitRowNowView(
                item: .init(id: UUID(), visionGroupId: nil, name: "Drink Water", emoji: "💧", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 3, total: 8), completed: false, friends: [])
            )
            .preferredColorScheme(.dark)
            .padding()
        }.frame(height: 160)

        ZStack {
            Color.black.ignoresSafeArea()
            HabitRowNowView(
                item: .init(id: UUID(), visionGroupId: nil, name: "Work Time", emoji: "💻", type: .timer, startAt: Date(), endAt: Date().addingTimeInterval(3600), progress: .time(total: 3600, remaining: 1800), completed: false, friends: [])
            )
            .preferredColorScheme(.dark)
            .padding()
        }.frame(height: 160)
    }
}
