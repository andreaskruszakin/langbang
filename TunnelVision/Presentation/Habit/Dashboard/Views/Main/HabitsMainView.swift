import SwiftUI
import ConfettiSwiftUI

struct HabitsMainView: View {
    let now: Date
    let titlePrefix: String
    let titleSuffix: String
    let streakCount: Int
    @Binding var showStreakDetail: Bool
    let cardRewardProgress: HabitsViewModel.MainCardRewardProgress
    let activeRows: [HabitsViewModel.HabitsMainRowDisplay]
    let completedRows: [HabitsViewModel.HabitsMainRowDisplay]
    let confettiHabitId: UUID?
    let confettiTriggerToken: Int
    let onMenuTap: () -> Void
    let onAddTap: () -> Void
    let onRowTap: (HabitsMainRow) -> Void
    let onActionPressDown: (HabitsMainRow) -> Void
    let onActionTap: (HabitsMainRow) -> Void

    @State private var showCompleted: Bool = false
    @State private var rowFrames: [UUID: CGRect] = [:]
    @State private var overlayGlobalOrigin: CGPoint = .zero
    @State private var rowConfettiPoint: CGPoint = .zero
    @State private var rowConfettiTrigger: Int = 0

    // MARK: - Body

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                HabitUnlockProgressRow(
                    progress: cardRewardProgress,
                    now: now
                )

                // Active Habits Section
                ForEach(Array(activeRows.enumerated()), id: \.element.id) { index, row in
                    HabitsMainRowView(
                        display: row,
                        onTap: { onRowTap(row.row) },
                        onActionPressDown: { onActionPressDown(row.row) },
                        onActionTap: { onActionTap(row.row) }
                    )
                    .equatable()
                    .captureHabitRowFrame(id: row.id)
                    .transition(.scale(scale: 0.95, anchor: .center).combined(with: .opacity))
                    .zIndex(Double(1000 - index))
                }

                // Completed Section Footer
                // We wrap this in a stable container to prevent jumpy layout shifts
                VStack(spacing: 16) {
                    if !completedRows.isEmpty {
                        // Completed Items List
                        if showCompleted {
                            ForEach(Array(completedRows.enumerated()), id: \.element.id) { index, row in
                                HabitsMainRowView(
                                    display: row,
                                    onTap: { onRowTap(row.row) },
                                    onActionPressDown: { onActionPressDown(row.row) },
                                    onActionTap: { onActionTap(row.row) }
                                )
                                .equatable()
                                .transition(.scale(scale: 0.95, anchor: .center).combined(with: .opacity))
                                .zIndex(Double(index))
                            }
                        }

                        // Toggle Pill
                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                                showCompleted.toggle()
                            }
                        } label: {
                            CompletedTogglePill(
                                count: completedRows.count,
                                isExpanded: showCompleted
                            )
                        }
                        .buttonStyle(.plain)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                        .zIndex(1001)
                    }
                }
                .animation(.spring(response: 0.4, dampingFraction: 0.85), value: showCompleted)
                .animation(.spring(response: 0.4, dampingFraction: 0.85), value: completedRows.isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: activeRows.map(\.id))
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: completedRows.map(\.id))
        }
        .coordinateSpace(name: HabitsMainRowFrameCoordinateSpace.name)
        .overlay {
            GeometryReader { overlayProxy in
                let origin = overlayProxy.frame(in: .global).origin
                ZStack(alignment: .topLeading) {
                    HabitsMainConfettiEmitter(trigger: $rowConfettiTrigger)
                        .position(rowConfettiPoint)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onAppear { overlayGlobalOrigin = origin }
                .onChange(of: origin) { _, newOrigin in
                    overlayGlobalOrigin = newOrigin
                }
            }
            .allowsHitTesting(false)
        }
        .onPreferenceChange(HabitRowFramePreferenceKey.self) { frames in
            rowFrames = frames
        }
        .onChange(of: confettiTriggerToken) { _, _ in
            guard let targetId = confettiHabitId else { return }
            guard let frame = rowFrames[targetId] else { return }
            rowConfettiPoint = CGPoint(
                x: frame.midX - overlayGlobalOrigin.x,
                y: frame.midY - overlayGlobalOrigin.y
            )
            rowConfettiTrigger += 1
        }
        .scrollIndicators(.hidden)
        .background(alignment: .top) {
            HabitsTopFluidLight()
        }
        .navigationTitle("")
        .toolbarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Menu", systemImage: "list.bullet.indent", action: onMenuTap)
                .font(.system(size: 16, weight: .semibold))
                .labelStyle(.iconOnly)
        }
        ToolbarItem(placement: .principal) {
            HStack(spacing: 4) {
                Text(titlePrefix)
                    .foregroundStyle(.white)
                Text(titleSuffix)
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.semibold))
        }
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: .topBarTrailing) {
                StreakBadge(count: streakCount, showStreakDetail: $showStreakDetail)
            }
            .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarTrailing) {
                StreakBadge(count: streakCount, showStreakDetail: $showStreakDetail)
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Add Habit", systemImage: "plus", action: onAddTap)
                .font(.system(size: 16, weight: .semibold))
                .labelStyle(.iconOnly)
        }
    }
}

private struct HabitsTopFluidLight: View {
    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                stops: [
                    .init(color: Color(red: 0.82, green: 0.94, blue: 1), location: 0),
                    .init(color: Color(red: 0.38, green: 0.43, blue: 0.45).opacity(0), location: 1)
                ],
                startPoint: UnitPoint(x: 0.5, y: 0),
                endPoint: UnitPoint(x: 0.5, y: 1)
            )
            .frame(maxWidth: .infinity)
            .frame(height: 268)
            .blur(radius: 72.45)
            .opacity(0.26)

            LinearGradient(
                colors: [
                    .clear,
                    .black.opacity(0.45),
                    .black.opacity(0.92),
                    .black
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(maxWidth: .infinity)
            .frame(height: 320)
        }
        .mask(
            LinearGradient(
                colors: [
                    .white,
                    .white.opacity(0.9),
                    .clear
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .frame(height: 320)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }
}

private struct HabitsMainRowView: View, Equatable {
    let display: HabitsViewModel.HabitsMainRowDisplay
    let onTap: () -> Void
    let onActionPressDown: () -> Void
    let onActionTap: () -> Void

    @State private var isPressed = false
    @State private var completedLongPressFeedbackTrigger = false

    static func == (lhs: HabitsMainRowView, rhs: HabitsMainRowView) -> Bool {
        lhs.display == rhs.display
    }

    var body: some View {
        Group {
            if display.subtitleParts.isEmpty {
                let accentColor = display.visionGlowHex.flatMap(ColorHex.fromHex)
                HabitRowCard(
                    emoji: display.row.emoji,
                    showsTrailing: display.showsTrailing,
                    cardStyle: display.cardStyle,
                    emojiOpacity: display.emojiOpacity,
                    accentColor: accentColor,
                    title: {
                        HabitRowTitle(text: display.row.title, color: display.titleColor, isStrikethrough: display.isStrikethrough)
                    },
                    subtitle: { EmptyView() },
                    trailing: {
                        rowTrailingView
                    }
                )
            } else {
                let accentColor = display.visionGlowHex.flatMap(ColorHex.fromHex)
                HabitRowCard(
                    emoji: display.row.emoji,
                    showsTrailing: display.showsTrailing,
                    cardStyle: display.cardStyle,
                    emojiOpacity: display.emojiOpacity,
                    accentColor: accentColor,
                    title: {
                        HabitRowTitle(text: display.row.title, color: display.titleColor, isStrikethrough: display.isStrikethrough)
                    },
                    subtitle: {
                        HabitRowSubtitle(parts: display.subtitleParts)
                    },
                    trailing: {
                        rowTrailingView
                    }
                )
            }
        }
        .scaleEffect(display.row.isCompleted && isPressed ? 0.96 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isPressed)
        .sensoryFeedback(.impact(weight: .light), trigger: completedLongPressFeedbackTrigger)
        .onTapGesture {
            onTap() // Always trigger tap
        }
        .accessibilityAddTraits(.isButton)
        .onLongPressGesture(minimumDuration: 0.01, maximumDistance: 12, pressing: { pressing in
            if display.row.isCompleted {
                isPressed = pressing
            }
        }, perform: {
            if display.row.isCompleted {
                completedLongPressFeedbackTrigger.toggle()
            }
        })
    }

    @ViewBuilder
    private var rowTrailingView: some View {
        if display.showsHealthGauge {
            HabitRowHealthGauge(progress: display.healthCompletionRatio ?? 0)
        } else if display.showsActionButton {
            HabitRowActionButton(
                style: display.row.actionStyle,
                accessibilityLabel: display.row.actionAccessibilityLabel,
                onPressDown: onActionPressDown,
                onTap: onActionTap
            )
        }
    }
}

private struct HabitsMainConfettiEmitter: View {
    @Binding var trigger: Int
    private let confettiBlurRadius: CGFloat = 0.9

    var body: some View {
        Color.clear
            .frame(width: 2, height: 2)
            .confettiCannon(
                trigger: $trigger,
                num: 50,
                openingAngle: .degrees(0),
                closingAngle: .degrees(360),
                radius: 200,
                repetitions: 1,
                repetitionInterval: 0.1,
                hapticFeedback: false
            )
            .blur(radius: confettiBlurRadius)
    }
}

struct HabitsMainRowFrameCoordinateSpace {
    static let name = "habits-main-row-frame-space"
}

private struct HabitRowFramePreferenceKey: PreferenceKey {
    static var defaultValue: [UUID: CGRect] = [:]

    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

private extension View {
    func captureHabitRowFrame(id: UUID) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.preference(
                    key: HabitRowFramePreferenceKey.self,
                    value: [id: proxy.frame(in: .global)]
                )
            }
        )
    }
}

private struct HabitRowHealthGauge: View {
    let progress: Double

    private let gaugeSize: CGFloat = HabitRowTokens.actionSize

    private var clampedProgress: Double {
        max(0, min(1, progress))
    }

    private var percentValue: Int {
        Int((clampedProgress * 100).rounded())
    }

    var body: some View {
        HabitRowActionRing(
            size: gaugeSize,
            baseRingStyle: .solid,
            progress: clampedProgress,
            baseRingColor: .white.opacity(0.2),
            progressRingColor: .white,
            lineWidth: 3,
            useNativeProgressRing: false
        ) {
            Text("\(percentValue)%")
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Health progress \(percentValue) percent")
        .accessibilityAddTraits(.updatesFrequently)
    }
}

private struct CompletedTogglePill: View {
    let count: Int
    let isExpanded: Bool
    private let transitionDuration: Double = 0.22
    private let transitionBlur: CGFloat = 6

    var body: some View {
        ZStack {
            labelView(
                icon: "arrow.up",
                title: "Show less",
                isVisible: isExpanded
            )
            labelView(
                icon: "checkmark.circle.fill",
                title: "\(count) completed",
                isVisible: !isExpanded
            )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .glassCard(
            cornerRadius: 999,
            tint: Color(red: 0.47, green: 0.47, blue: 0.5).opacity(0.16),
            style: .interactive
        )
    }

    private func labelView(icon: String, title: String, isVisible: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.gray)
                .contentTransition(.symbolEffect(.replace.magic(fallback: .downUp.wholeSymbol), options: .nonRepeating))

            Text(title)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.gray)
        }
        .opacity(isVisible ? 1 : 0)
        .blur(radius: isVisible ? 0 : transitionBlur)
        .animation(.easeInOut(duration: transitionDuration), value: isVisible)
    }
}

// MARK: - Interactive Preview

private struct HabitsMainViewPreview: View {
    @State private var completedIds: Set<UUID> = []
    @State private var progressValues: [UUID: Double] = [:]

    // Static IDs so they persist across state changes
    private let habitIds = (0..<6).map { _ in UUID() }

    private var previewRows: [HabitsMainRow] {
        [
            makeRow(
                index: 0,
                emoji: "\u{1F4DE}",
                title: "Call grandpa",
                subtitle: [.muted("Daily")],
                baseStyle: .complete
            ),
            makeRow(
                index: 1,
                emoji: "\u{1F9D8}",
                title: "Stretch",
                subtitle: [.muted("Daily")],
                baseStyle: .complete
            ),
            makeRow(
                index: 2,
                emoji: "\u{1F4DA}",
                title: "Study",
                subtitle: [.emphasized("0"), .muted("/3"), .muted(" times")],
                baseStyle: .add
            ),
            makeRow(
                index: 3,
                emoji: "\u{1F4AA}",
                title: "Workout",
                subtitle: [.emphasized("1"), .muted("/3"), .muted(" sets")],
                baseStyle: .progressAdd(1.0 / 3.0)
            ),
            makeRow(
                index: 4,
                emoji: "\u{1F9D8}\u{200D}\u{2642}\u{FE0F}",
                title: "Meditate",
                subtitle: [.muted("Remaining "), .emphasized("9:46")],
                baseStyle: .progressComplete(0.6)
            ),
            makeRow(
                index: 5,
                emoji: "\u{1F3CB}\u{FE0F}",
                title: "Gym",
                subtitle: [.muted("8:00 AM – 9:00 AM")],
                baseStyle: .start
            )
        ]
    }

    private func makeRow(
        index: Int,
        emoji: String,
        title: String,
        subtitle: [HabitRowSubtitlePart],
        baseStyle: HabitRowActionStyle
    ) -> HabitsMainRow {
        let id = habitIds[index]
        let isCompleted = completedIds.contains(id)
        let trackedProgress = progressValues[id]

        // Determine action style based on tracked progress
        let actionStyle: HabitRowActionStyle
        switch baseStyle {
        case .add:
            // .add becomes .progressAdd once progress is tracked
            if let progress = trackedProgress {
                actionStyle = progress >= 1.0 ? .complete : .progressAdd(progress)
            } else {
                actionStyle = .add
            }
        case .start:
            // .start becomes .progressComplete once started
            if let progress = trackedProgress {
                actionStyle = progress >= 1.0 ? .complete : .progressComplete(progress)
            } else {
                actionStyle = .start
            }
        case .progressAdd(let base):
            let current = trackedProgress ?? base
            actionStyle = current >= 1.0 ? .complete : .progressAdd(current)
        case .progressComplete(let base):
            let current = trackedProgress ?? base
            actionStyle = current >= 1.0 ? .complete : .progressComplete(current)
        case .complete:
            actionStyle = .complete
        }

        return HabitsMainRow(
            id: id,
            emoji: emoji,
            title: title,
            subtitleParts: subtitle,
            actionStyle: actionStyle,
            actionAccessibilityLabel: "Complete \(title)",
            isCompleted: isCompleted
        )
    }

    var body: some View {
        NavigationStack {
            let sections = HabitsViewModel.HabitsMainRowDisplayMapper.sections(
                from: previewRows,
                visionColorHexById: [:]
            )
            HabitsMainView(
                now: Date.now,
                titlePrefix: "Today",
                titleSuffix: ", 20 Jan",
                streakCount: 37,
                showStreakDetail: .constant(false),
                cardRewardProgress: .init(currentValue: 10, goalValue: 20, cooldownUntil: nil),
                activeRows: sections.activeRows,
                completedRows: sections.completedRows,
                confettiHabitId: nil,
                confettiTriggerToken: 0,
                onMenuTap: {},
                onAddTap: {},
                onRowTap: { _ in },
                onActionPressDown: { _ in },
                onActionTap: { row in handleActionTap(row) }
            )
        }
        .preferredColorScheme(.dark)
        .appBackground()
    }

    private func handleActionTap(_ row: HabitsMainRow) {
        switch row.actionStyle {
        case .complete:
            // Direct completion
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                _ = completedIds.insert(row.id)
            }

        case .progressAdd(let current):
            // Increment progress by ~33%
            let newValue = min(1.0, current + 0.34)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                progressValues[row.id] = newValue
                if newValue >= 1.0 {
                    _ = completedIds.insert(row.id)
                }
            }

        case .progressComplete:
            // Complete with progress (fills to 100%)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                progressValues[row.id] = 1.0
                _ = completedIds.insert(row.id)
            }

        case .add:
            // First tap: start tracking progress at 33%
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                progressValues[row.id] = 0.34
            }

        case .start:
            // First tap: start with 20% progress
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                progressValues[row.id] = 0.2
            }
        }
    }
}

#Preview("Main Habits View") {
    HabitsMainViewPreview()
}
