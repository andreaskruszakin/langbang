import SwiftUI
import UIKit

// MARK: - Slider Interaction State
/// Tracks the state of the slider gesture for proper horizontal/vertical classification.
enum SliderGestureState {
    case idle
    case pending(startLocation: CGPoint)  // Waiting to classify direction
    case horizontal                        // Locked to horizontal dragging
    case vertical                          // Let parent scroll handle it
}

// MARK: - HabitRowNowProgressBackground
/// Background progress fill for track habit cards.
/// - Drag horizontally to scrub progress.
/// - Proper horizontal/vertical gesture classification to avoid scroll conflicts.
/// - Taps pass through to parent (e.g., to open detail view).
struct HabitRowNowProgressBackground: View {
    let progress: CGFloat
    let isDragging: Bool
    /// Total number of reps (e.g., 8 for "3/8"). Used for haptics on step changes.
    let totalSteps: Int
    /// If true, slider interaction is disabled (e.g., for 1/1 habits).
    let isDisabled: Bool
    /// Called when user taps to jump progress (ratio 0–1).
    let onTapToJump: ((CGFloat) -> Void)?
    /// Called when drag starts.
    let onDragStart: (() -> Void)?
    /// Called during drag with the new ratio (0–1).
    let onDragChange: ((CGFloat) -> Void)?
    /// Called when drag ends with the final ratio (0–1).
    let onDragEnd: ((CGFloat) -> Void)?
    
    // MARK: - Constants
    // Require strong horizontal intent; bias toward letting vertical scrolls pass
    private let horizontalThreshold: CGFloat = 18
    private let verticalBiasMargin: CGFloat = 12  // vertical wins unless clearly horizontal
    private let cornerRadius: CGFloat = 16
    
    // MARK: - State
    @State private var gestureState: SliderGestureState = .idle
    @State private var dragStartRatio: CGFloat = 0
    @State private var lastStepIndex: Int = -1
    @State private var showChevronEffect: Bool = false
    
    // MARK: - Haptics
    private let impactGenerator = UIImpactFeedbackGenerator(style: .light)
    
    init(
        progress: CGFloat,
        isDragging: Bool,
        totalSteps: Int = 1,
        isDisabled: Bool = false,
        onTapToJump: ((CGFloat) -> Void)? = nil,
        onDragStart: (() -> Void)? = nil,
        onDragChange: ((CGFloat) -> Void)? = nil,
        onDragEnd: ((CGFloat) -> Void)? = nil
    ) {
        self.progress = progress
        self.isDragging = isDragging
        self.totalSteps = max(1, totalSteps)
        self.isDisabled = isDisabled
        self.onTapToJump = onTapToJump
        self.onDragStart = onDragStart
        self.onDragChange = onDragChange
        self.onDragEnd = onDragEnd
    }
    
    var body: some View {
        GeometryReader { geo in
            // For disabled 1/1 habits, show nothing
            if isDisabled && totalSteps <= 1 {
                Color.clear
            } else {
                fillStyleProgress(geo: geo)
            }
        }
    }
    
    // MARK: - Fill Style (Track Habits)
    @ViewBuilder
    private func fillStyleProgress(geo: GeometryProxy) -> some View {
        let p = max(0, min(1, progress))
        let fillWidth = min(geo.size.width + 2, p * geo.size.width + 2)
        
        ZStack(alignment: .leading) {
            // Background fill
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(isDragging ? AnyShapeStyle(Color.white) : AnyShapeStyle(.quaternary))
                .frame(width: geo.size.width, height: geo.size.height)
                .mask(
                    HStack(spacing: 0) {
                        Rectangle().frame(width: fillWidth)
                        Spacer(minLength: 0)
                    }
                )
                .animation(.interactiveSpring(response: 0.35, dampingFraction: 0.85), value: progress)
                .animation(.easeInOut(duration: 0.12), value: isDragging)
            
            // Chevron indicator (only when progress is 0 and not dragging)
            if !isDisabled && totalSteps > 1 && !isDragging && progress < 0.001 {
                chevronIndicator(height: geo.size.height)
            }
        }
        .contentShape(Rectangle())
        // Drag gesture for scrubbing - requires minimum movement to activate
        .simultaneousGesture(
            dragGesture(geoWidth: geo.size.width),
            including: isDisabled || totalSteps <= 1 ? .none : .all
        )
        .onAppear {
            // Trigger chevron wiggle on appear
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                showChevronEffect = true
            }
        }
    }
    
    // MARK: - Chevron Indicator
    @ViewBuilder
    private func chevronIndicator(height: CGFloat) -> some View {
        Image(systemName: "chevron.forward.2")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Color.white.opacity(0.3))
            .symbolEffect(.wiggle.byLayer, options: .repeat(.periodic(delay: 3.0)))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
            .frame(height: height)
    }
    
    // MARK: - Drag Gesture
    private func dragGesture(geoWidth: CGFloat) -> some Gesture {
        // Higher min distance to avoid accidental horizontal capture during vertical scroll
        DragGesture(minimumDistance: 12, coordinateSpace: .local)
            .onChanged { value in
                handleDragChanged(value: value, geoWidth: geoWidth)
            }
            .onEnded { value in
                handleDragEnded(value: value, geoWidth: geoWidth)
            }
    }
    
    private func handleDragChanged(value: DragGesture.Value, geoWidth: CGFloat) {
        switch gestureState {
        case .idle:
            gestureState = .pending(startLocation: value.startLocation)
            dragStartRatio = progress
            lastStepIndex = currentStepIndex(for: progress)
            impactGenerator.prepare()
            
        case .pending(let startLocation):
            let dx = abs(value.location.x - startLocation.x)
            let dy = abs(value.location.y - startLocation.y)
            
            // Wait for enough movement to classify
            guard dx > 5 || dy > 5 else { return }
            
            // Classify: horizontal only if clearly horizontal; otherwise vertical wins
            if dx > dy + verticalBiasMargin && dx > horizontalThreshold {
                gestureState = .horizontal
                onDragStart?()
            } else if dy > dx {
                gestureState = .vertical
            }
            
        case .horizontal:
            let delta = value.translation.width / geoWidth
            let newRatio = max(0, min(1, dragStartRatio + delta))
            
            // If user changes to vertical after initial horizontal, release to scroll
            let dy = abs(value.translation.height)
            let dx = abs(value.translation.width)
            if dy > dx + verticalBiasMargin {
                gestureState = .vertical
                return
            }
            
            // Check for step change and trigger haptic
            let newStepIndex = currentStepIndex(for: newRatio)
            if newStepIndex != lastStepIndex {
                triggerHaptic()
                lastStepIndex = newStepIndex
            }
            
            onDragChange?(newRatio)
            
        case .vertical:
            // Let parent handle vertical scrolling
            break
        }
    }
    
    private func handleDragEnded(value: DragGesture.Value, geoWidth: CGFloat) {
        defer { gestureState = .idle }
        
        switch gestureState {
        case .horizontal:
            let delta = value.translation.width / geoWidth
            let newRatio = max(0, min(1, dragStartRatio + delta))
            let snappedRatio = snapToStep(newRatio)
            triggerHaptic()
            onDragEnd?(snappedRatio)
            
        case .pending:
            // Gesture ended without classification - let it pass through to parent
            break
            
        case .idle, .vertical:
            break
        }
    }
    
    // MARK: - Helpers
    private func currentStepIndex(for ratio: CGFloat) -> Int {
        guard totalSteps > 1 else { return 0 }
        return Int(round(ratio * CGFloat(totalSteps)))
    }
    
    private func snapToStep(_ ratio: CGFloat) -> CGFloat {
        guard totalSteps > 1 else { return ratio }
        let step = 1.0 / CGFloat(totalSteps)
        return (ratio / step).rounded() * step
    }
    
    private func triggerHaptic() {
        impactGenerator.impactOccurred()
    }
}

// MARK: - Legacy Initializer (backwards compatibility)
extension HabitRowNowProgressBackground {
    /// Legacy initializer for existing code that doesn't need interaction.
    init(progress: CGFloat, isDragging: Bool) {
        self.init(
            progress: progress,
            isDragging: isDragging,
            totalSteps: 1,
            isDisabled: true,
            onTapToJump: nil,
            onDragStart: nil,
            onDragChange: nil,
            onDragEnd: nil
        )
    }
}

// MARK: - Preview
#Preview {
    struct PreviewWrapper: View {
        @State private var progress: CGFloat = 0.4
        @State private var isDragging = false
        
        var body: some View {
            ZStack {
                Color.black.ignoresSafeArea()
                VStack(spacing: 40) {
                    // Interactive slider (8 steps)
                    VStack(alignment: .leading) {
                        Text("Interactive (8 steps)").foregroundStyle(.gray).font(.caption)
                        HabitRowNowProgressBackground(
                            progress: progress,
                            isDragging: isDragging,
                            totalSteps: 8,
                            isDisabled: false,
                            onTapToJump: { ratio in
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    progress = (ratio * 8).rounded() / 8
                                }
                            },
                            onDragStart: { isDragging = true },
                            onDragChange: { ratio in
                                progress = ratio
                            },
                            onDragEnd: { ratio in
                                isDragging = false
                                progress = ratio
                            }
                        )
                        .frame(height: 80)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    
                    // Disabled (1/1 habit) - completely hidden
                    VStack(alignment: .leading) {
                        Text("Disabled (1/1 habit)").foregroundStyle(.gray).font(.caption)
                        ZStack {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color.gray.opacity(0.15))
                            HabitRowNowProgressBackground(
                                progress: 0.0,
                                isDragging: false,
                                totalSteps: 1,
                                isDisabled: true
                            )
                        }
                        .frame(height: 80)
                    }
                }
                .padding()
            }
        }
    }
    return PreviewWrapper().preferredColorScheme(.dark)
}
