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
    /// Set once Today's rows have risen in. Kept by the screen so a tab switch never replays it.
    @Binding var hasRevealedRows: Bool
    /// Opens sign-up when the habits live only on this phone. Nil hides the offer.
    var onSaveHabits: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showCompleted: Bool = false
    @State private var rowFrames = RowFrameBox()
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
                    .modifier(TodayRowRise(index: index, isShown: hasRevealedRows, reduceMotion: reduceMotion))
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
                            withAnimation(.smooth) {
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
                .animation(.smooth, value: showCompleted)
                .animation(.smooth, value: completedRows.isEmpty)

                if let onSaveHabits {
                    SaveHabitsRow(action: onSaveHabits)
                        .padding(.top, 8)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
            .animation(.smooth, value: activeRows.map(\.id))
            .animation(.smooth, value: completedRows.map(\.id))
        }
        .onAppear(perform: revealRowsIfNeeded)
        .onChange(of: activeRows.isEmpty && completedRows.isEmpty) { _, _ in revealRowsIfNeeded() }
        .coordinateSpace(name: HabitsMainRowFrameCoordinateSpace.name)
        .overlay {
            ZStack(alignment: .topLeading) {
                HabitsMainConfettiEmitter(trigger: $rowConfettiTrigger)
                    .position(rowConfettiPoint)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
        }
        .onPreferenceChange(HabitRowFramePreferenceKey.self) { frames in
            rowFrames.frames = frames
        }
        .onChange(of: confettiTriggerToken) { _, _ in
            guard let targetId = confettiHabitId else { return }
            guard let frame = rowFrames.frames[targetId] else { return }
            rowConfettiPoint = CGPoint(x: frame.midX, y: frame.midY)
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

    /// Lets Today's rows rise in the first time there are any, and never again.
    private func revealRowsIfNeeded() {
        guard !hasRevealedRows, !(activeRows.isEmpty && completedRows.isEmpty) else { return }
        hasRevealedRows = true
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
                    .init(color: DSColors.auroraIce, location: 0),
                    .init(color: DSColors.auroraSlate.opacity(0), location: 1)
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
        .scaleEffect(isPressed ? 0.97 : 1.0)
        .animation(.snappy, value: isPressed)
        .sensoryFeedback(.impact(weight: .light), trigger: completedLongPressFeedbackTrigger)
        .onTapGesture {
            onTap() // Always trigger tap
        }
        .accessibilityAddTraits(.isButton)
        .onLongPressGesture(minimumDuration: 0.01, maximumDistance: 12, pressing: { pressing in
            isPressed = pressing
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
            // Stable for UI tests while the spoken label changes with the habit's state.
            .accessibilityIdentifier("habit-action-\(display.row.title)")
        }
    }
}

/// Today's rows fade and rise 8pt the first time they appear. The first three stagger by 40ms
/// and the rest arrive with the third. With Reduce Motion they only fade.
private struct TodayRowRise: ViewModifier {
    let index: Int
    let isShown: Bool
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || reduceMotion ? 0 : 8)
            .animation(.smooth.delay(reduceMotion ? 0 : Double(min(index, 2)) * 0.04), value: isShown)
    }
}

/// A quiet offer under Today's habits to make an account, shown while they live only on this
/// phone.
private struct SaveHabitsRow: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Save your habits")
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                    Text("Make an account so they come with you to a new phone.")
                        .font(.system(.footnote, weight: .regular))
                        .foregroundStyle(.gray)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(.footnote, weight: .semibold))
                    .foregroundStyle(.gray)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: HabitRowTokens.cornerRadius)
        }
        .buttonStyle(PressEffectButtonStyle(scale: 0.97))
        .accessibilityIdentifier("today-save-habits")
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

/// Holds the latest row frames outside SwiftUI's change tracking. The frames move on every
/// scroll frame but are only read when confetti fires, so keeping them in plain `@State` would
/// re-run the whole screen's body 60 to 120 times a second while scrolling.
private final class RowFrameBox {
    var frames: [UUID: CGRect] = [:]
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
                    value: [id: proxy.frame(in: .named(HabitsMainRowFrameCoordinateSpace.name))]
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
            .animation(.snappy, value: count)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .glassCard(
            cornerRadius: 999,
            tint: DSColors.gray47.opacity(0.16),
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
                .font(.system(.body, weight: .medium))
                .foregroundStyle(.gray)
                .contentTransition(.numericText())
        }
        .opacity(isVisible ? 1 : 0)
        .blur(radius: isVisible ? 0 : transitionBlur)
        .animation(.snappy, value: isVisible)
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
                onActionTap: { row in handleActionTap(row) },
                hasRevealedRows: .constant(true)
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
