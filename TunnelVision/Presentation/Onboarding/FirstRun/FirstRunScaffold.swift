import SwiftUI

/// Which way a step change travels. Forward pushes in from the trailing edge, back from the
/// leading edge, like a navigation stack.
enum FirstRunDirection {
    case forward
    case back
}

/// The frame every variant's step sits in: back button and progress on top, the debug switcher
/// on the first step, the step's content, and its buttons pinned to the bottom.
struct FirstRunScaffold<Content: View, Actions: View>: View {
    let progress: CGFloat
    let isFirstStep: Bool
    let onBack: (() -> Void)?
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    var body: some View {
        ZStack(alignment: .top) {
            FluidAuroraBackground()

            VStack(spacing: 0) {
                if isFirstStep {
                    FirstRunVariantSwitcher()
                        .padding(.top, 8)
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
                .background(BackgroundTokens.touchTarget)
        }
    }
}

/// Three letters that restart the first run in another variant. Debug builds only, so the
/// interviewer can flip between them live and a release build never shows it.
struct FirstRunVariantSwitcher: View {
    @Environment(\.firstRunSwitch) private var firstRunSwitch

    var body: some View {
        #if DEBUG
        if let firstRunSwitch {
            HStack(spacing: 2) {
                ForEach(FirstRunVariant.allCases) { variant in
                    let isCurrent = variant == firstRunSwitch.current
                    Button {
                        firstRunSwitch.select(variant)
                    } label: {
                        Text(variant.rawValue)
                            .font(.system(.footnote, weight: .semibold))
                            .foregroundStyle(isCurrent ? .white : .gray)
                            .frame(width: 36, height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(isCurrent ? Color.white.opacity(0.16) : .clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Variant \(variant.rawValue), \(variant.name)")
                    .accessibilityAddTraits(isCurrent ? .isSelected : [])
                    .accessibilityIdentifier("first-run-switch-\(variant.rawValue)")
                }
            }
            .padding(2)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.white.opacity(0.08))
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("first-run-switcher")
        }
        #endif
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
