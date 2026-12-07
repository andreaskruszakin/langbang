// A: Pick from the wall.
// Answers walk problems 1 (the hero shows habits she cannot tap) and 3 (thirteen screens and
// no habit at the end): the chips on the first screen are the choice, one more screen sets when
// each happens, then Today.
// Deletes: all four questions, both statement screens, the result screens, the account wall.

import SwiftUI

struct FirstRunWallVariant: View {
    let services: FirstRunServices

    private enum Step: Int {
        case wall
        case times
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step: Step = .wall
    @State private var direction: FirstRunDirection = .forward
    /// Picked habits in the order they were tapped.
    @State private var picked: [StarterHabit] = []
    @State private var times: [String: FirstRunTimeOfDay] = [:]
    @State private var isFinishing = false

    var body: some View {
        FirstRunScaffold(
            progress: step == .wall ? 0.5 : 1,
            isFirstStep: step == .wall,
            onBack: { go(to: .wall, .back) }
        ) {
            ZStack {
                switch step {
                case .wall:
                    FirstRunHabitWall(picked: $picked)
                        .firstRunStepTransition(direction, reduceMotion: reduceMotion)
                case .times:
                    timesStep
                        .firstRunStepTransition(direction, reduceMotion: reduceMotion)
                }
            }
        } actions: {
            switch step {
            case .wall:
                FirstRunPrimaryButton(
                    title: picked.isEmpty ? "Pick a habit to start" : "Start with \(picked.count == 1 ? "this one" : "these \(picked.count)")",
                    isDisabled: picked.isEmpty,
                    identifier: "first-run-a-start"
                ) {
                    go(to: .times, .forward)
                }
            case .times:
                FirstRunPrimaryButton(
                    title: isFinishing ? "Adding your habits" : "Add them to my day",
                    isDisabled: isFinishing,
                    identifier: "first-run-a-finish",
                    action: finish
                )
            }
        }
    }

    private var timesStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                FirstRunHeading(
                    title: "When does each one happen?",
                    subtitle: "Today lists them in this order. You can change it any time."
                )
                .firstRunRise(0)

                VStack(spacing: 12) {
                    ForEach(Array(picked.enumerated()), id: \.element.id) { index, habit in
                        FirstRunTimeRow(
                            habit: habit,
                            time: Binding(
                                get: { times[habit.id] ?? habit.time },
                                set: { times[habit.id] = $0 }
                            )
                        )
                        .firstRunRise(index + 1)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private func go(to next: Step, _ travel: FirstRunDirection) {
        direction = travel
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .smooth) { step = next }
    }

    private func finish() {
        guard !isFinishing else { return }
        isFinishing = true
        let habits = picked.map { FirstRunHabit(starter: $0, time: times[$0.id]) }
        Task { await services.finish(FirstRunResult(habits: habits)) }
    }
}

// MARK: - The wall

/// Every starter habit as a chip. The rows drift a little from side to side until the first
/// touch, then settle and stay put so the person can read and pick.
struct FirstRunHabitWall: View {
    @Binding var picked: [StarterHabit]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var isSettled = false
    @State private var startDate = Date.now
    @State private var selectionTrigger = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                FirstRunHeading(
                    title: "Pick a few habits to start with",
                    subtitle: "TunnelVision keeps track of them every day. Three is a good start."
                )
                .firstRunRise(0)

                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: isDriftPaused)) { context in
                    let elapsed = isDriftPaused ? 0 : context.date.timeIntervalSince(startDate)
                    FirstRunChipFlow(spacing: 8, lineSpacing: 10, driftTime: elapsed, driftAmount: isDriftPaused ? 0 : 10) {
                        ForEach(StarterHabits.all) { habit in
                            FirstRunHabitChip(
                                habit: habit,
                                isPicked: picked.contains(habit),
                                action: { toggle(habit) }
                            )
                        }
                    }
                }
                .firstRunRise(1)
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in settle() })
        .sensoryFeedback(.selection, trigger: selectionTrigger)
    }

    /// The drift stops for good after the first touch, and never runs with Reduce Motion or in
    /// the background.
    private var isDriftPaused: Bool {
        isSettled || reduceMotion || scenePhase != .active
    }

    private func settle() {
        guard !isSettled else { return }
        withAnimation(.smooth) { isSettled = true }
    }

    private func toggle(_ habit: StarterHabit) {
        settle()
        selectionTrigger += 1
        let isFirst = picked.isEmpty
        let animation: Animation = reduceMotion ? .easeOut(duration: 0.15) : (isFirst ? .bouncy : .snappy)
        withAnimation(animation) {
            if let index = picked.firstIndex(of: habit) {
                picked.remove(at: index)
            } else {
                picked.append(habit)
            }
        }
    }
}

/// A starter habit as a chip that fills when picked.
struct FirstRunHabitChip: View {
    let habit: StarterHabit
    let isPicked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(habit.emoji)
                    .accessibilityHidden(true)
                Text(habit.title)
                    .font(.system(.callout, weight: .medium))
                    .foregroundStyle(isPicked ? .black : .white)
                if isPicked {
                    Image(systemName: "checkmark")
                        .font(.system(.caption, weight: .bold))
                        .foregroundStyle(.black)
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                Capsule(style: .continuous)
                    .fill(isPicked ? Color.white : Color.white.opacity(0.12))
            )
        }
        .buttonStyle(PressEffectButtonStyle(scale: 0.97))
        .accessibilityLabel(habit.title)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .accessibilityIdentifier("first-run-chip-\(habit.title)")
    }
}

/// Lays chips out in lines that wrap. Given a drift, each line sways sideways by up to
/// `driftAmount` points, out of step with its neighbours.
struct FirstRunChipFlow: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat
    var driftTime: Double = 0
    var driftAmount: CGFloat = 0

    private func drift(_ line: Int) -> CGFloat {
        guard driftAmount > 0 else { return 0 }
        return CGFloat(sin(driftTime * 0.5 + Double(line) * 1.3)) * driftAmount
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let lines = lines(for: subviews, width: width)
        let height = lines.reduce(0) { $0 + $1.height } + CGFloat(max(lines.count - 1, 0)) * lineSpacing
        let usedWidth = lines.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? usedWidth, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for (lineIndex, line) in lines(for: subviews, width: bounds.width).enumerated() {
            var x = bounds.minX + drift(lineIndex)
            for index in line.indices {
                let size = subviews[index].sizeThatFits(.init(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: .init(size))
                x += size.width + spacing
            }
            y += line.height + lineSpacing
        }
    }

    private struct Line {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func lines(for subviews: Subviews, width: CGFloat) -> [Line] {
        var lines: [Line] = []
        var current = Line()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.init(width: width, height: nil))
            let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if needed > width, !current.indices.isEmpty {
                lines.append(current)
                current = Line()
            }
            current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty { lines.append(current) }
        return lines
    }
}

// MARK: - Time of day

/// A picked habit with its three times of day, the default already chosen.
struct FirstRunTimeRow: View {
    let habit: StarterHabit
    @Binding var time: FirstRunTimeOfDay

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text(habit.emoji)
                    .accessibilityHidden(true)
                Text(habit.title)
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            FirstRunSegments(
                options: FirstRunTimeOfDay.allCases,
                selection: $time,
                title: \.title,
                identifier: "first-run-time-\(habit.title)"
            )
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: HabitRowTokens.cornerRadius)
    }
}

/// A row of plain options where one is chosen. The highlight slides between them on `.snappy`.
/// Built here rather than with `StyledSegmentedPicker` because its labels have to wrap at large
/// text sizes, which a `UISegmentedControl` cannot do.
struct FirstRunSegments<Option: Hashable & Identifiable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: KeyPath<Option, String>
    let identifier: String

    @Namespace private var highlight
    @State private var trigger = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 2))
            : AnyLayout(HStackLayout(spacing: 2))
        layout {
            ForEach(options) { option in
                let isSelected = option == selection
                Button {
                    guard !isSelected else { return }
                    trigger += 1
                    withAnimation(.snappy) { selection = option }
                } label: {
                    Text(option[keyPath: title])
                        .font(.system(.subheadline, weight: .medium))
                        .foregroundStyle(isSelected ? .white : .gray)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Color.white.opacity(0.16))
                                    .matchedGeometryEffect(id: "highlight", in: highlight)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option[keyPath: title])
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("\(identifier)-\(option[keyPath: title])")
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
        .sensoryFeedback(.selection, trigger: trigger)
    }
}
