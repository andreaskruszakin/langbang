import SwiftUI

/// Which way a step change travels. Forward pushes in from the trailing edge, back from the
/// leading edge, like a navigation stack.
enum FirstRunDirection {
    case forward
    case back
}

/// The frame every step sits in: back button and progress on top from the second step on, the
/// step's content, and its buttons pinned to the bottom.
struct FirstRunScaffold<Content: View, Actions: View>: View {
    let progress: CGFloat
    let isFirstStep: Bool
    let onBack: (() -> Void)?
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ZStack(alignment: .top) {
            FluidAuroraBackground()

            VStack(spacing: 0) {
                if isFirstStep {
                    // The first step has nowhere to go back to; keep the heading where later steps put it.
                    Color.clear.frame(height: 40)
                } else {
                    OnboardingQuestionTopBar(progress: progress, onBack: { onBack?() })
                        .padding(.horizontal, 14)
                        .animation(.smooth, value: progress)
                }
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) { actions }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 16)
                // At accessibility sizes the step scrolls under the buttons, so they get a solid
                // ground. At other sizes nothing reaches them and the background runs through.
                .background(
                    (dynamicTypeSize.isAccessibilitySize ? Color.black : BackgroundTokens.touchTarget)
                        .ignoresSafeArea(edges: .bottom)
                )
        }
    }
}

/// Lays chips out in lines that wrap.
struct FirstRunChipFlow: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let lines = lines(for: subviews, width: width)
        let height = lines.reduce(0) { $0 + $1.height } + CGFloat(max(lines.count - 1, 0)) * lineSpacing
        let usedWidth = lines.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? usedWidth, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in lines(for: subviews, width: bounds.width) {
            var x = bounds.minX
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

/// A step heading: what is being asked, in the person's words, with an optional line under it.
struct FirstRunHeading: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(.title, weight: .semibold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(.system(.body, weight: .regular))
                    .foregroundStyle(.gray)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The primary button of a step: the existing `ActionButton`, with one light tap on press.
struct FirstRunPrimaryButton: View {
    let title: String
    var isDisabled = false
    var identifier: String
    let action: () -> Void

    @State private var tapTrigger = false

    var body: some View {
        ActionButton(title: title, style: .primary, isDisabled: isDisabled, enableHaptics: false) {
            tapTrigger.toggle()
            action()
        }
        .sensoryFeedback(.impact(weight: .light), trigger: tapTrigger)
        .contentTransition(.numericText())
        .accessibilityIdentifier(identifier)
    }
}

extension View {
    /// Pushes a step in from the side it travels from. With Reduce Motion the steps crossfade.
    func firstRunStepTransition(_ direction: FirstRunDirection, reduceMotion: Bool) -> some View {
        let insertion: AnyTransition = reduceMotion ? .opacity
            : .move(edge: direction == .forward ? .trailing : .leading).combined(with: .opacity)
        let removal: AnyTransition = reduceMotion ? .opacity
            : .move(edge: direction == .forward ? .leading : .trailing).combined(with: .opacity)
        return transition(.asymmetric(insertion: insertion, removal: removal))
    }

    /// Fades and rises 8pt once when the step appears. Only the first three items stagger, 40ms
    /// apart; the rest arrive with the third. Reduce Motion keeps the fade and drops the rise.
    func firstRunRise(_ index: Int = 0) -> some View {
        modifier(FirstRunRise(index: index))
    }
}

private struct FirstRunRise: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || reduceMotion ? 0 : 8)
            .onAppear {
                guard !isShown else { return }
                let delay = reduceMotion ? 0 : Double(min(index, 2)) * 0.04
                withAnimation(.smooth.delay(delay)) { isShown = true }
            }
    }
}
