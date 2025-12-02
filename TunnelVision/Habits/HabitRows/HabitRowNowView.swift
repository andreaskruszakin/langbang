import SwiftUI
import Combine

// MARK: - HabitRowNowView (orchestrator)
// Slim container that composes subviews and manages interaction + celebration

struct HabitRowNowView: View {
    let item: HabitInstance
    var showNowHeader: Bool = true
    /// Day-streak value (consecutive days with at least one completed habit)
    /// as of the currently selected date. Provided by `HabitsViewModel`.
    var streakCount: Int?
    var onTrackProgressCommit: ((UUID, Double) -> Void)? = nil
    var onComplete: ((UUID) -> Void)? = nil
    var onOpenDetail: (() -> Void)? = nil

    @State private var mainCardHeight: CGFloat = 0
    @State private var mainCardWidth: CGFloat = 0
    @State private var isDragging: Bool = false
    @State private var dragProgress: CGFloat? = nil
    @State private var dragStartRatio: CGFloat = 0
    @State private var isCompleting: Bool = false
    @State private var showStreakOverlay: Bool = false
    @Namespace private var glassNS
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    @State private var nowTick: Date = Date()

    var body: some View {
        ZStack {
            if #available(iOS 26.0, *) {
                GlassEffectContainer(spacing: 8) {
                    if !isCompleting {
                        // Main row content (cards)
                        rowContent
                            .modifier(ApplyGlassID(id: "now-main-\(item.id)", namespace: glassNS))
                    }

                    if isCompleting {
                        // Unified surface aligned to row bounds
                        CompletingGlassSurface(
                            height: mainCardHeight,
                            glassId: "now-unified-\(item.id)",
                            namespace: glassNS
                        )
                    }
                }
                .glassEffectTransition(.matchedGeometry)
            } else {
                // Fallback path without glass matched geometry
                rowContent

                if isCompleting {
                    CompletingGlassSurface(
                        height: mainCardHeight,
                        glassId: "now-unified-\(item.id)",
                        namespace: glassNS
                    )
                }
            }
            
            // Streak overlay on TOP of everything (outside GlassEffectContainer)
            // Uses frame(maxWidth/maxHeight) to fill the ZStack bounds without forcing a specific size
            StreakCelebrationView(isPresented: showStreakOverlay, streakCount: streakCount)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(false)
        }
        // Ensure proper rendering for context menu preview (prevents clipping)
        .compositingGroup()
        // Update state with measured size
        .onPreferenceChange(MainCardSizePreferenceKey.self) { size in
            if size.height > 0 { mainCardHeight = size.height }
            if size.width > 0 { mainCardWidth = size.width }
        }
        // Ticking for timer habits; keeps countdown and background progress in sync
        .onReceive(timer) { now in
            guard hasTimeCountdown, item.startAt != nil, !isCompleting else { return }
            nowTick = now
            if timerRemaining(at: now) <= 0 {
                startCompletionIfPossible()
            }
        }
        .onAppear {
            nowTick = Date()
        }
        .onDisappear {
            // Ensure cleanup when the row is removed from the list
            isCompleting = false
            showStreakOverlay = false
        }
    }

    // Extracted row content so we can attach overlays to the same layout bounds
    private var rowContent: some View {
        HStack(spacing: 8) {
            trackAwareMainCard
                .contentShape(.rect(cornerRadius: 16))
                .onTapGesture { onOpenDetail?() }

            HabitRowNowTrailingCard(
                isTrackType: isTrackType,
                isDragging: isDragging,
                liveTrackCountText: liveTrackCountText,
                mainCardHeight: mainCardHeight,
                onTap: { startCompletionIfPossible() }
            )
        }
        .tv_hidden(isCompleting)
        .allowsHitTesting(!isCompleting)
    }

    private var effectiveProgress: CGFloat {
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
        guard let start = item.startAt else { return 0 }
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
    private var headerNow: some View {
        HStack(spacing: 8) {
            // Details text (e.g., "Daily, 4h" or "Daily, 22:00 – 6:00")
            Text(detailsText)
                .foregroundStyle(.gray)
                .font(.footnote)
        }
    }
    
    /// Details text showing frequency and duration/time (e.g., "Daily, 4h" or "Daily, 22:00 – 6:00")
    private var detailsText: String {
        let prefix = "Daily"
        switch item.type {
        case .schedule:
            guard let s = item.startAt, let e = item.endAt else { return prefix }
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "H:mm"
            return "\(prefix), \(f.string(from: s)) – \(f.string(from: e))"
        case .track:
            if case .reps(let done, let total) = item.progress, total > 1 {
                // Only show progress if there's a real goal (total > 1)
                return "\(prefix), \(done)/\(total)"
            }
            return prefix
        case .timer:
            if case .time(let total, _) = item.progress {
                return "\(prefix), \(prettyHM(total))"
            }
            return prefix
        }
    }
    
    private func prettyHM(_ seconds: TimeInterval) -> String {
        let t = Int(seconds)
        let h = t / 3600
        let m = (t % 3600) / 60
        if h > 0 {
            return m > 0 ? "\(h)h \(m)m" : "\(h)h"
        }
        return "\(m)m"
    }

    private func startCompletionIfPossible() {
        guard !isCompleting else { return }
        isCompleting = true
        withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) { showStreakOverlay = true }
        // After display window, trigger completion but KEEP overlay and hidden cards
        // until this view is removed from the Now list by the parent.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            onComplete?(item.id)
        }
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
