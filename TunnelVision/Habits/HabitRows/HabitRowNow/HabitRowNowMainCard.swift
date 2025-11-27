import SwiftUI

/// Main content card: emoji, title, header, pill, avatars with a progress background.
struct HabitRowNowMainCard<Header: View, Avatars: View, Pill: View>: View {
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
    let avatars: () -> Avatars
    let remainingPill: () -> Pill
    
    /// Whether to use strip-style progress (for timer habits).
    private var useStripStyle: Bool { item.type == .timer }
    
    // Legacy initializer for backwards compatibility
    init(
        item: HabitInstance,
        showNowHeader: Bool,
        isDragging: Bool,
        effectiveProgress: CGFloat,
        mainCardHeight: Binding<CGFloat>,
        mainCardWidth: Binding<CGFloat>,
        headerNow: @escaping () -> Header,
        avatars: @escaping () -> Avatars,
        remainingPill: @escaping () -> Pill
    ) {
        self.item = item
        self.showNowHeader = showNowHeader
        self.isDragging = isDragging
        self.effectiveProgress = effectiveProgress
        self._mainCardHeight = mainCardHeight
        self._mainCardWidth = mainCardWidth
        self.sliderTotalSteps = 1
        self.isSliderDisabled = true
        self.onSliderTapToJump = nil
        self.onSliderDragStart = nil
        self.onSliderDragChange = nil
        self.onSliderDragEnd = nil
        self.headerNow = headerNow
        self.avatars = avatars
        self.remainingPill = remainingPill
    }
    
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
        headerNow: @escaping () -> Header,
        avatars: @escaping () -> Avatars,
        remainingPill: @escaping () -> Pill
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
        self.avatars = avatars
        self.remainingPill = remainingPill
    }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Text(item.emoji)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.name).font(.headline)
                if showNowHeader { headerNow().padding(.top, 4) }
                remainingPill().padding(.top, 12)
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
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .modifier(MainCardGlass())
        .background(
            GeometryReader { geo in
                Color.clear
                    .preference(key: MainCardSizePreferenceKey.self, value: geo.size)
            }
        )
        .contentShape(.rect(cornerRadius: 24))
    }
}

#Preview {
    let friends: [HabitFriend] = [
        .init(id: UUID(), name: "Ava", avatarURL: URL(string: "https://picsum.photos/seed/ava/64")),
        .init(id: UUID(), name: "Ben", avatarURL: URL(string: "https://picsum.photos/seed/ben/64"))
    ]
    let trackItem = HabitInstance(id: UUID(), visionGroupId: nil, name: "Drink Water", emoji: "💧", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 3, total: 8), completed: false, friends: friends)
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
                headerNow: { HStack(spacing: 4) { Text("Ongoing").foregroundStyle(.gray).font(.footnote) } },
                avatars: { HabitRowNowAvatarsView(friends: friends, size: 18) },
                remainingPill: { HabitRowNowRemainingPill(text: "Remaining 5/8") }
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
                headerNow: { HStack(spacing: 4) { Text("Now").foregroundStyle(.gray).font(.footnote) } },
                avatars: { EmptyView() },
                remainingPill: { HabitRowNowRemainingPill(text: "Remaining 00:45:00") }
            )
            .frame(width: 300)
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}
