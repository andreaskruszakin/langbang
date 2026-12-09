import SwiftUI

// The pieces every onboarding step is built from, drawn on paper: the heading, the option rows and
// chips, the red button and the text button, the back button with its track, the rise each step
// arrives with, and the review card. Sizes come from `LBOnboard`, colours from `LBColor`.

/// A step's scrolling page: the heading, then whatever the step asks. When it runs longer than
/// the screen (the smallest iPhone, larger text) it scrolls under the button, which stays put.
struct OnboardingPage<Content: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LBOnboard.headingToBody) {
                OnboardingHeading(title: title, subtitle: subtitle)
                    .onboardingRise(0)
                content
                    .padding(.horizontal, LBOnboard.gutter)
                    .onboardingRise(1)
            }
            .padding(.top, LBOnboard.headingTop)
            .padding(.bottom, LBOnboard.gutter)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// The question in heavy type, set tight, and one gray line under it.
struct OnboardingHeading: View {
    let title: String
    var subtitle: String?
    @ScaledMetric(relativeTo: .largeTitle) private var size = LBOnboard.headline
    @ScaledMetric(relativeTo: .body) private var subtitleSize = LBOnboard.subtitle

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(LBFont.headline(size))
                .tracking(-0.02 * size)
                .foregroundStyle(LBColor.paperInk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: subtitleSize))
                    .foregroundStyle(LBColor.paperMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, LBOnboard.headingInset)
    }
}

/// One pickable row: white on paper, tinted red with a check when picked, dimmed with a note
/// ("Soon") when it can't be picked. `detail` is a second, smaller line, as on Daily.
struct OptionRow<Label: View>: View {
    let selected: Bool
    var enabled = true
    var note: String?
    let identifier: String
    let action: () -> Void
    @ViewBuilder let label: Label
    @ScaledMetric(relativeTo: .body) private var height = LBOnboard.option

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                label
                    .font(.system(size: 17, weight: selected ? .semibold : .medium))
                    .foregroundStyle(LBColor.paperInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if selected {
                    LBIcon.caught.image(20)
                        .foregroundStyle(LBColor.accent)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                } else if let note {
                    Text(note)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(LBColor.paperMuted)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .frame(minHeight: height)
            .background(selected ? LBColor.paperPicked : LBColor.paperCard,
                        in: RoundedRectangle(cornerRadius: LBOnboard.optionCorner, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: LBOnboard.optionCorner, style: .continuous))
            .opacity(enabled ? 1 : 0.55)
        }
        .buttonStyle(PressStyle())
        .disabled(!enabled)
        .animation(LBMotion.press, value: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// An option's name with a smaller line under it.
struct OptionLabel: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
            Text(detail)
                .font(.system(size: 13.5))
                .foregroundStyle(LBColor.paperMuted)
        }
    }
}

/// A topic chip: its kanji, then its name. Tinted when picked.
struct ChoiceChip: View {
    let glyph: String
    let name: String
    let selected: Bool
    var enabled = true
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(glyph).font(LBFont.japanese(18, weight: .bold))
                Text(name).font(.system(size: 16, weight: selected ? .semibold : .medium))
            }
            .foregroundStyle(LBColor.paperInk)
            .padding(.horizontal, 18)
            .frame(height: LBOnboard.chip)
            .background(selected ? LBColor.paperPicked : LBColor.paperCard, in: Capsule())
            .opacity(enabled ? 1 : 0.55)
        }
        .buttonStyle(PressStyle())
        .disabled(!enabled)
        .animation(LBMotion.press, value: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// The main button: a red pill, 56 tall. Disabled, it goes to the paper fill.
struct BangPillStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var height = LBOnboard.button

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 18, weight: .bold))
            .tracking(-0.18)
            .foregroundStyle(isEnabled ? LBColor.onAccent : LBColor.paperMuted)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(isEnabled ? LBColor.accent : LBColor.paperFill, in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(LBMotion.press, value: configuration.isPressed)
    }
}

/// The quiet second choice over the main button: "Not now", "Skip, we just met".
struct PaperTextButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(LBColor.paperMuted)
            .frame(maxWidth: .infinity, minHeight: LBOnboard.textButton)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(LBMotion.press, value: configuration.isPressed)
    }
}

/// The back button in a soft circle and the progress track beside it.
struct OnboardingTopBar: View {
    let progress: CGFloat
    let onBack: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(LBColor.paperInk)
                    .frame(width: LBOnboard.back, height: LBOnboard.back)
                    .background(LBColor.paperFill, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(OnboardingCopy.back)
            .accessibilityIdentifier("back")
            Capsule()
                .fill(LBColor.paperFill)
                .frame(height: LBOnboard.track)
                .overlay(alignment: .leading) {
                    // The fill grows by scale from the leading edge, so the bar animates on transform.
                    Capsule()
                        .fill(LBColor.paperInk)
                        .scaleEffect(x: max(0.02, progress), y: 1, anchor: .leading)
                }
                .clipShape(Capsule())
                .animation(LBMotion.arrive, value: progress)
                .accessibilityElement()
                .accessibilityLabel("Progress")
                .accessibilityValue(Text(Double(progress), format: .percent.precision(.fractionLength(0))))
        }
        .frame(height: LBOnboard.back)
        .padding(.horizontal, LBOnboard.gutter)
        .padding(.top, LBOnboard.barTop)
    }
}

/// The ¡! mark in the accent, the way the icon draws it in type.
struct BangMark: View {
    let size: CGFloat
    var color = LBColor.accent

    var body: some View {
        Text("¡!")
            .font(.system(size: size, weight: .black))
            .tracking(-0.06 * size)
            .foregroundStyle(color)
            .accessibilityHidden(true)
    }
}

/// Five small stars in the accent.
struct Stars: View {
    var size: CGFloat = 11

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { _ in
                Image(systemName: "star.fill").font(.system(size: size))
            }
        }
        .foregroundStyle(LBColor.accent)
        .accessibilityHidden(true)
    }
}

/// A review on a white card that floats over paper: title, byline, stars, the text.
struct ReviewCard: View {
    let review: OnboardingSamples.Review

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(review.title)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(review.byline)
                    .font(.system(size: 12.5))
                    .foregroundStyle(LBColor.paperMuted)
                    .multilineTextAlignment(.trailing)
            }
            Stars().padding(.top, 5)
            Text(review.text)
                .font(.system(size: 14.5))
                .padding(.top, 6)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(LBColor.paperInk)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LBColor.paperCard, in: RoundedRectangle(cornerRadius: LBOnboard.smallCorner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: LBOnboard.smallCorner, style: .continuous)
            .strokeBorder(LBColor.paperEdge, lineWidth: 0.5))
        .shadow(color: LBColor.paperShadow, radius: 14, y: 12)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(review.title), five stars, \(review.byline). \(review.text)")
    }
}

extension View {
    /// Fades and rises 8 points as a step arrives, `index` times 40 ms after the first piece.
    /// Reduce Motion keeps the fade and drops the rise.
    func onboardingRise(_ index: Int) -> some View {
        modifier(OnboardingRise(index: index))
    }
}

private struct OnboardingRise: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 8)
            .onAppear {
                withAnimation(LBMotion.arrive.delay(reduceMotion ? 0 : Double(index) * LBMotion.stagger)) { shown = true }
            }
    }
}
