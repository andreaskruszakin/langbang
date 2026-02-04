import SwiftUI

// MARK: - HabitRowNowView (orchestrator)
// Slim container that composes subviews and manages interaction + celebration

struct HabitRowNowView: View {
    let item: HabitInstance
    let now: Date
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
    var visionGlowColor: Color? = nil

    let shieldRepository: ShieldRepositoryProtocol
    @State private var breakStartTime: Date? = nil

    private var breakStateReader: HabitBreakStateReader {
        HabitBreakStateReader(shieldRepository: shieldRepository)
    }

    var body: some View {
        ZStack {
            // Main row content (cards)
            rowContent
        }
        // Ensure proper rendering for context menu preview (prevents clipping)
        .compositingGroup()
        // Ticking for timer/schedule habits; keeps countdown and background progress in sync
        // SKIP timer updates for past days - state should be determined immediately
        .onChange(of: now) { _, newNow in
            guard !isPastDay else { return } // No live updates for past days
            updateBreakState(now: newNow)
            if hasTimeCountdown, item.startAt != nil, timerRemaining(at: newNow) <= 0 {
                startCompletionIfPossible()
            }
        }
        .onChange(of: item.id) { _, _ in
            // Re-check break state for new item (only for current day)
            if !isPastDay {
                updateBreakState(now: now)
            }
        }
        .onAppear {
            // Only check break state for current day (not past days)
            if !isPastDay {
                updateBreakState(now: now)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .habitBreakStateChanged)) { notification in
            // Update break state when notification received for this habit
            guard let habitId = notification.object as? UUID, habitId == item.id else { return }
            if !isPastDay {
                updateBreakState(now: now)
            }
        }
    }

    // Extracted row content so we can attach overlays to the same layout bounds
    private var rowContent: some View {
        HabitRowCard(
            emoji: item.emoji,
            accentColor: visionGlowColor,
            title: {
                HabitRowTitle(text: item.name)
            },
            subtitle: {
                if showNowHeader {
                    headerNow
                }
            },
            trailing: {
                HabitRowActionButton(
                    style: actionStyle,
                    accessibilityLabel: "Complete \(item.name)"
                ) {
                    handleActionTap()
                }
            }
        )
        .onTapGesture { onOpenDetail?() }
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
            return CGFloat(timerProgress(at: now))
        case .reps:
            return CGFloat(item.progress.ratio)
        }
    }

    private var isTrackType: Bool { item.type == .track }
    private var actionStyle: HabitRowActionStyle {
        let progress = Double(effectiveProgress)
        if isTrackType {
            if case .reps(let done, let total) = item.progress {
                if total <= 1 {
                    return .complete
                }
                let remaining = max(0, total - done)
                if remaining <= 1 {
                    return progress > 0 ? .progressComplete(progress) : .complete
                }
            }
            return progress > 0 ? .progressAdd(progress) : .add
        }
        return progress > 0 ? .progressComplete(progress) : .complete
    }

    private var hasTimeCountdown: Bool {
        if case .time = item.progress { return true }
        return false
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

    // MARK: - Subviews
    
    /// Header view using extension helpers
    private var headerNow: some View {
        makeHeaderNow(
            item: item,
            breakStartTime: breakStartTime,
            nowTick: now,
            showRecurrenceLabel: showRecurrenceLabel
        )
    }

    private func updateBreakState(now: Date) {
        breakStartTime = breakStateReader.breakStartTime(habitId: item.id, for: now)
    }

    private func handleActionTap() {
        if isTrackType, case .reps(let done, let total) = item.progress, total > 0 {
            let next = min(total, done + 1)
            let ratio = Double(next) / Double(total)
            onTrackProgressCommit?(item.id, ratio)
            if ratio >= 1 { startCompletionIfPossible() }
            return
        }
        startCompletionIfPossible()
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
    let factory = MockAppContainer()
    // Give the preview a dark backdrop so the glass reads correctly
    VStack(spacing: 20) {
        ZStack {
            AppBackground()
            HabitRowNowView(
                item: .init(id: UUID(), visionGroupId: nil, name: "Drink Water", emoji: "💧", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 3, total: 8), completed: false, friends: []),
                now: Date(),
                shieldRepository: factory.system.shieldRepository
            )
            .preferredColorScheme(.dark)
            .padding()
        }.frame(height: 160)
        
        ZStack {
            AppBackground()
            HabitRowNowView(
                item: .init(id: UUID(), visionGroupId: nil, name: "Stretch", emoji: "🧘", type: .track, startAt: nil, endAt: nil, progress: .reps(done: 0, total: 1), completed: false, friends: []),
                now: Date(),
                shieldRepository: factory.system.shieldRepository
            )
            .preferredColorScheme(.dark)
            .padding()
        }.frame(height: 160)

        ZStack {
            AppBackground()
            HabitRowNowView(
                item: .init(id: UUID(), visionGroupId: nil, name: "Work Time", emoji: "💻", type: .timer, startAt: Date(), endAt: Date().addingTimeInterval(3600), progress: .time(total: 3600, remaining: 1800), completed: false, friends: []),
                now: Date(),
                shieldRepository: factory.system.shieldRepository
            )
            .preferredColorScheme(.dark)
            .padding()
        }.frame(height: 160)
    }
}
