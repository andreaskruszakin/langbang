import SwiftUI

/// Main content card: emoji, title, progress header with a progress background.
struct HabitRowNowMainCard<Header: View>: View {
    let item: HabitInstance
    let showNowHeader: Bool
    let isDragging: Bool
    let effectiveProgress: CGFloat
    @Binding var mainCardHeight: CGFloat
    @Binding var mainCardWidth: CGFloat
    
    // Slider interaction parameters
    let sliderTotalSteps: Int
    let isSliderDisabled: Bool
    let onSliderTapToJump: ((CGFloat) -> Void)?
    let onSliderDragStart: (() -> Void)?
    let onSliderDragChange: ((CGFloat) -> Void)?
    let onSliderDragEnd: ((CGFloat) -> Void)?
    
    let headerNow: () -> Header
    
    /// Whether to use strip-style progress (for timer and schedule habits).
    private var useStripStyle: Bool { item.type == .timer || item.type == .schedule }
    
    // Full initializer with slider callbacks
    init(
        item: HabitInstance,
        showNowHeader: Bool,
        isDragging: Bool,
        effectiveProgress: CGFloat,
        mainCardHeight: Binding<CGFloat>,
        mainCardWidth: Binding<CGFloat>,
        sliderTotalSteps: Int,
        isSliderDisabled: Bool,
        onSliderTapToJump: ((CGFloat) -> Void)?,
        onSliderDragStart: (() -> Void)?,
        onSliderDragChange: ((CGFloat) -> Void)?,
        onSliderDragEnd: ((CGFloat) -> Void)?,
        headerNow: @escaping () -> Header
    ) {
        self.item = item
        self.showNowHeader = showNowHeader
        self.isDragging = isDragging
        self.effectiveProgress = effectiveProgress
        self._mainCardHeight = mainCardHeight
        self._mainCardWidth = mainCardWidth
        self.sliderTotalSteps = sliderTotalSteps
        self.isSliderDisabled = isSliderDisabled
        self.onSliderTapToJump = onSliderTapToJump
        self.onSliderDragStart = onSliderDragStart
        self.onSliderDragChange = onSliderDragChange
        self.onSliderDragEnd = onSliderDragEnd
        self.headerNow = headerNow
    }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Text(item.emoji)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name).font(.headline).lineLimit(1)
                if showNowHeader { headerNow() }
            }
            Spacer(minLength: 0)
        }
        .opacity(isDragging ? 0.0 : 1.0)
        .animation(.easeInOut(duration: 0.15), value: isDragging)
        .padding(.vertical, 16.0)
        .padding(.horizontal, 16)
        .background(alignment: .leading) {
            if useStripStyle {
                // Timer habits use the thin strip at the bottom
                HabitRowNowProgressStrip(progress: effectiveProgress)
            } else {
                // Track habits use the fill-style progress
                HabitRowNowProgressBackground(
                    progress: effectiveProgress,
                    isDragging: isDragging,
                    totalSteps: sliderTotalSteps,
                    isDisabled: isSliderDisabled,
                    onTapToJump: onSliderTapToJump,
                    onDragStart: onSliderDragStart,
                    onDragChange: onSliderDragChange,
                    onDragEnd: onSliderDragEnd
                )
            }
        }
        .frame(maxWidth: .infinity, minHeight: 72) // Ensure stable minimum height on cold launch
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .modifier(MainCardGlass())
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { updateSizeIfNeeded(geo.size) }
                    .onChange(of: geo.size) { _, newSize in
                        updateSizeIfNeeded(newSize)
                    }
            }
        )
        .contentShape(.rect(cornerRadius: 16))
    }

    private func updateSizeIfNeeded(_ size: CGSize) {
        guard size.height > 0 && size.height < 200 else { return }
        guard size.width > 0 else { return }
        let newHeight = size.height
        let newWidth = size.width
        if newHeight != mainCardHeight || newWidth != mainCardWidth {
            DispatchQueue.main.async {
                mainCardHeight = newHeight
                mainCardWidth = newWidth
            }
        }
    }
}

#Preview {
    let trackItem = HabitInstance(id: UUID(), visionGroupId: nil, name: "Drink Water", emoji: "💧", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 3, total: 8), completed: false, friends: [])
    let timerItem = HabitInstance(id: UUID(), visionGroupId: nil, name: "Work Time", emoji: "💻", type: .timer, startAt: Date(), endAt: Date().addingTimeInterval(3600), progress: .time(total: 3600, remaining: 2700), completed: false, friends: [])

    return ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 20) {
            // Track habit with fill progress
            HabitRowNowMainCard(
                item: trackItem,
                showNowHeader: true,
                isDragging: false,
                effectiveProgress: 0.4,
                mainCardHeight: .constant(100),
                mainCardWidth: .constant(320),
                sliderTotalSteps: 8,
                isSliderDisabled: false,
                onSliderTapToJump: { _ in },
                onSliderDragStart: {},
                onSliderDragChange: { _ in },
                onSliderDragEnd: { _ in },
                headerNow: {
                    Text("Daily, 4/8")
                        .foregroundStyle(.gray)
                        .font(.footnote)
                }
            )
            .frame(width: 300)
            
            // Timer habit with strip progress
            HabitRowNowMainCard(
                item: timerItem,
                showNowHeader: true,
                isDragging: false,
                effectiveProgress: 0.25,
                mainCardHeight: .constant(100),
                mainCardWidth: .constant(320),
                sliderTotalSteps: 1,
                isSliderDisabled: true,
                onSliderTapToJump: nil,
                onSliderDragStart: nil,
                onSliderDragChange: nil,
                onSliderDragEnd: nil,
                headerNow: {
                    Text("Daily, 1h")
                        .foregroundStyle(.gray)
                        .font(.footnote)
                }
            )
            .frame(width: 300)
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}
