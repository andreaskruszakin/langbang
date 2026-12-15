import SwiftUI

// The pieces every onboarding step is built from: the headline that lands word by
// word, the question page around it, the option rows and chips that answer back when picked, the
// main button that sleeps until there is an answer, the top bar with its flame, the rise each piece
// arrives with, and the review card. Sizes come from `LBOnboard`, colours from `LBColor`.

/// A question screen: the headline with its last line on a fixed line of the screen, room for Bang
/// and his bubble under it, then whatever the step asks. When that runs longer than the screen
/// (the smallest iPhone, larger text) it scrolls under the button, which stays put.
struct QuestionPage<Content: View>: View {
    let headline: OnboardingHeadline
    @ViewBuilder let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        headline = OnboardingHeadline(title: title)
        self.content = content()
    }

    init(headline: OnboardingHeadline, @ViewBuilder content: () -> Content) {
        self.headline = headline
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            headline
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .frame(height: LBOnboard.Place.headlineBottom - LBOnboard.Place.headlineTop)
                .padding(.top, LBOnboard.Place.headlineTop)
                .padding(.horizontal, LBOnboard.headingInset)
            Color.clear
                .frame(height: LBOnboard.Place.bodyTop - LBOnboard.Place.headlineBottom)
                .accessibilityHidden(true)
            ScrollView {
                content
                    .padding(.horizontal, LBOnboard.gutter)
                    .padding(.top, 2)
                    .padding(.bottom, LBOnboard.gutter)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

/// One word of a headline. `accent` sets it in red, as "92%" on Result.
struct HeadlineWord {
    let text: String
    var accent = false
}

/// A headline in heavy type that lands word by word: each word rises 16 points with a small turn,
/// 30 ms after the one before, on the onboarding spring. It is one `Text` the whole time, so it
/// wraps, scales down and reads to VoiceOver as a sentence. A headline that would run past its
/// space steps its size down instead of pushing anything. Reduce Motion shows it at once.
struct OnboardingHeadline: View {
    let words: [HeadlineWord]
    var size: CGFloat = LBOnboard.headline
    /// Hello's headline lands after the wordmark, three words in.
    var firstWord = 0
    /// 0 at rest; animated to 1 and back, the red words pop (Result's number).
    var pop: Double = 0
    @ScaledMetric(relativeTo: .largeTitle) private var scale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var elapsed: Double = 0

    init(title: String, size: CGFloat = LBOnboard.headline, firstWord: Int = 0) {
        words = title.split(separator: " ").map { HeadlineWord(text: String($0)) }
        self.size = size
        self.firstWord = firstWord
    }

    init(words: [HeadlineWord], pop: Double = 0) {
        self.words = words
        self.pop = pop
    }

    private var total: Double {
        Double(firstWord + words.count) * WordRise.gap + LBOnboard.Dials.pageMove
    }

    var body: some View {
        let points = size * scale
        joined
            .font(LBFont.headline(points))
            .tracking(-0.02 * points)
            .foregroundStyle(LBColor.text)
            .minimumScaleFactor(0.6)
            .textRenderer(WordRise(elapsed: reduceMotion ? WordRise.landed : elapsed, pop: pop))
            .accessibilityAddTraits(.isHeader)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: total)) { elapsed = total }
            }
    }

    private var joined: Text {
        words.enumerated().reduce(Text("")) { text, item in
            let (index, word) = item
            let piece = Text(word.text)
                .foregroundStyle(word.accent ? LBColor.accentText : LBColor.text)
                .customAttribute(WordIndex(index: firstWord + index, accent: word.accent))
            return index == 0 ? piece : Text("\(text) \(piece)")
        }
    }
}

private struct WordIndex: TextAttribute {
    let index: Int
    let accent: Bool
}

/// Draws each word of a headline at its own point in the landing.
private struct WordRise: TextRenderer, Animatable {
    static let gap = 0.03
    /// Long past any headline's landing: every word at rest.
    static let landed: Double = 60
    var elapsed: Double
    var pop: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(elapsed, pop) }
        set {
            elapsed = newValue.first
            pop = newValue.second
        }
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            for run in line {
                guard let word = run[WordIndex.self] else {
                    context.draw(run)
                    continue
                }
                let progress = min(1, max(0, (elapsed - Double(word.index) * Self.gap) / LBOnboard.Dials.pageMove))
                let landed = LBOnboard.landing.value(at: progress)
                let grow = word.accent ? 1 + 0.15 * pop : 1
                let box = run.typographicBounds.rect
                var copy = context
                copy.opacity = min(1, landed)
                copy.translateBy(x: box.midX, y: box.midY + 16 * (1 - landed))
                copy.rotate(by: .degrees(4 * (1 - landed)))
                copy.scaleBy(x: grow, y: grow)
                copy.translateBy(x: -box.midX, y: -box.midY)
                copy.draw(run)
            }
        }
    }
}

extension LBOnboard {
    /// The mock's arrival curve, for the pieces drawn by hand (the headline's words).
    static let landing = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.3, y: 1.56),
                                          endControlPoint: UnitPoint(x: 0.45, y: 1))
}

/// A selected row fills like the primary button. Its icon tips and the check spins in.
/// A row that can't be picked yet is dimmed with a note ("Soon"); tapping it shakes it, and its
/// action says why.
struct OptionRow<Label: View>: View {
    let selected: Bool
    var ready = true
    var note: String?
    var icon: LBIcon?
    let identifier: String
    let action: () -> Void
    @ViewBuilder let label: Label
    @ScaledMetric(relativeTo: .body) private var height = LBOnboard.option
    @State private var pops = 0
    @State private var shakes = 0

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: LBOnboard.optionCorner, style: .continuous)
        Button {
            if ready { pops += 1 } else { shakes += 1 }
            action()
        } label: {
            HStack(spacing: 12) {
                if let icon {
                    icon.image(LBOnboard.optionIcon)
                        .foregroundStyle(selected ? LBColor.onPrimary : LBColor.text)
                        .rotationEffect(.degrees(selected ? -10 : 0))
                        .scaleEffect(selected ? 1.18 : 1)
                        .animation(LBMotion.onboard, value: selected)
                }
                label
                    .font(.system(size: 17, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? LBColor.onPrimary : LBColor.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let note {
                    Text(note)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(LBColor.textMuted)
                } else {
                    PickTick(selected: selected)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: height)
            .background { PickFill(selected: selected, shape: shape) }
            .contentShape(shape)
            .opacity(ready ? 1 : 0.78)
        }
        .buttonStyle(PressStyle(scale: 0.98))
        .modifier(Punch(trigger: pops))
        .modifier(Shake(trigger: shakes))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// A brief glint follows a pick. Keep the ink and fill on the same transition.
private struct PickFill<S: Shape>: View {
    let selected: Bool
    let shape: S

    var body: some View {
        shape
            .fill(selected ? LBColor.primary : LBColor.card)
            .overlay { if selected { FrostSweep() } }
            .clipShape(shape)
    }
}

/// The check at the end of a picked row, spinning in from 30%.
private struct PickTick: View {
    let selected: Bool

    var body: some View {
        LBIcon.caught.image(20)
            .foregroundStyle(LBColor.onPrimary)
            .opacity(selected ? 1 : 0)
            .scaleEffect(selected ? 1 : 0.3)
            .rotationEffect(.degrees(selected ? 0 : -40))
            .animation(LBMotion.onboard, value: selected)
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
                .foregroundStyle(.secondary)
        }
    }
}

/// A topic chip: its kanji tips when picked. A topic that is not ready shakes when tapped.
struct ChoiceChip: View {
    let glyph: String
    let name: String
    let selected: Bool
    var ready = true
    let identifier: String
    let action: () -> Void
    @State private var pops = 0
    @State private var shakes = 0

    var body: some View {
        Button {
            if ready { pops += 1 } else { shakes += 1 }
            action()
        } label: {
            HStack(spacing: 8) {
                Text(glyph)
                    .font(LBFont.japanese(18, weight: .bold))
                    .foregroundStyle(selected ? LBColor.onPrimary : LBColor.text)
                    .rotationEffect(.degrees(selected ? -10 : 0))
                    .scaleEffect(selected ? 1.2 : 1)
                    .animation(LBMotion.onboard, value: selected)
                Text(name)
                    .font(.system(size: 16, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? LBColor.onPrimary : LBColor.text)
            }
            .padding(.horizontal, 18)
            .frame(height: LBOnboard.chip)
            .background { PickFill(selected: selected, shape: Capsule()) }
            .contentShape(Capsule())
            .opacity(ready ? 1 : 0.78)
        }
        .buttonStyle(PressStyle(scale: 0.96))
        .modifier(Punch(trigger: pops))
        .modifier(Shake(trigger: shakes))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// The main button. Awake, it is white and moves on; asleep (nothing picked yet) it is gray,
/// and a tap on it shakes it and calls `asleep`, so Bang can say "Pick one first". It wakes with
/// one pop. Asleep it is also disabled, so VoiceOver and the UI tests read it as not available.
struct MainButton: View {
    let title: String
    var awake = true
    let identifier: String
    let action: () -> Void
    var asleep: () -> Void = {}
    @State private var pops = 0
    @State private var shakes = 0

    var body: some View {
        Button(title, action: action)
            .buttonStyle(BangPillStyle())
            .disabled(!awake)
            .overlay {
                if !awake {
                    Color.clear
                        .contentShape(Capsule())
                        .onTapGesture {
                            shakes += 1
                            asleep()
                        }
                        .accessibilityHidden(true)
                }
            }
            .modifier(Punch(trigger: pops))
            .modifier(Shake(trigger: shakes))
            .onChange(of: awake) { _, now in if now { pops += 1 } }
            .accessibilityIdentifier(identifier)
    }
}

/// Match Watch's white actions without changing the onboarding button's size.
struct BangPillStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var height = LBOnboard.button

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 18, weight: .bold))
            .tracking(-0.18)
            .foregroundStyle(isEnabled ? LBColor.onPrimary : LBColor.textMuted)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background {
                if isEnabled {
                    Capsule().fill(LBColor.primary).overlay { FrostSweep() }.clipShape(Capsule())
                } else {
                    Capsule().fill(LBColor.inkRaised)
                }
            }
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(LBMotion.press, value: configuration.isPressed)
            .animation(.easeOut(duration: 0.25), value: isEnabled)
    }
}

/// The quiet second choice over the main button: "Not now", "Skip, we just met".
struct OnboardingTextButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(LBColor.textMuted)
            .frame(maxWidth: .infinity, minHeight: LBOnboard.textButton)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(LBMotion.press, value: configuration.isPressed)
    }
}

extension FrostTrack {
    func onboardingRail() -> some View {
        frame(height: LBLayout.trackHeight)
            .containerRelativeFrame(.horizontal) { width, _ in
                max(1, width - LBLayout.trackMargins)
            }
    }
}

/// The flame pops once as the light reaches the next step.
struct OnboardingTopBar: View {
    let progress: CGFloat
    /// Changes on each new screen, for the flame's pop.
    let screen: Int
    let onBack: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(LBColor.text)
                    .frame(width: LBOnboard.back, height: LBOnboard.back)
                    .background(LBColor.inkRaised, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(PressStyle(scale: 0.92))
            .accessibilityLabel(OnboardingCopy.back)
            .accessibilityIdentifier("back")
            Spacer()
            LBIcon.streak.image(LBOnboard.flame)
                .foregroundStyle(LBColor.textMuted.mix(with: LBColor.text, by: Double(progress)))
                .animation(.easeOut(duration: 0.5), value: progress)
                .phaseAnimator([0.0, 1.0], trigger: reduceMotion ? 0 : screen) { content, pop in
                    content
                        .scaleEffect(1 + 0.45 * pop)
                        .rotationEffect(.degrees(-10 * pop))
                } animation: { pop in
                    pop == 1 ? .easeOut(duration: 0.175) : .spring(duration: 0.325, bounce: 0.4)
                }
        }
        .frame(height: LBOnboard.back)
        .overlay {
            FrostTrack(progress: progress, trigger: screen)
                .onboardingRail()
                .accessibilityElement()
                .accessibilityLabel("Progress")
                .accessibilityValue(Text(Double(progress), format: .percent.precision(.fractionLength(0))))
        }
        .padding(.horizontal, LBOnboard.gutter)
        .padding(.top, LBOnboard.barTop)
    }
}

/// A pop: down to 96%, past full size to the pick punch, and back, once per change of `trigger`.
struct Punch: ViewModifier {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 1.0, trigger: reduceMotion ? 0 : trigger) { view, scale in
            view.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack(\.self) {
                CubicKeyframe(0.96, duration: 0.126)
                CubicKeyframe(LBOnboard.Dials.pickPunch, duration: 0.147)
                CubicKeyframe(1, duration: 0.147)
            }
        }
    }
}

/// A head shake: side to side twice in 0.4 seconds, the mock's "no".
struct Shake: ViewModifier {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 0.0, trigger: reduceMotion ? 0 : trigger) { view, side in
            view
                .offset(x: 5 * side)
                .rotationEffect(.degrees(6 * side))
        } keyframes: { _ in
            KeyframeTrack(\.self) {
                CubicKeyframe(-1, duration: 0.08)
                CubicKeyframe(1, duration: 0.08)
                CubicKeyframe(-1, duration: 0.08)
                CubicKeyframe(1, duration: 0.08)
                CubicKeyframe(0, duration: 0.08)
            }
        }
    }
}

/// Five small stars in the review's ink.
struct Stars: View {
    var size: CGFloat = 11

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { _ in
                Image(systemName: "star.fill").font(.system(size: size))
            }
        }
        .foregroundStyle(LBColor.text)
        .accessibilityHidden(true)
    }
}

/// A review card: title, byline, stars and text.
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
                    .foregroundStyle(LBColor.textMuted)
                    .multilineTextAlignment(.trailing)
            }
            Stars().padding(.top, 5)
            Text(review.text)
                .font(.system(size: 14.5))
                .padding(.top, 6)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(LBColor.text)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LBColor.card, in: RoundedRectangle(cornerRadius: LBOnboard.smallCorner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: LBOnboard.smallCorner, style: .continuous)
            .strokeBorder(LBColor.hairline, lineWidth: 0.5))
        .shadow(color: LBColor.cardShadow, radius: 14, y: 12)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(review.title), five stars, \(review.byline). \(review.text)")
    }
}

extension View {
    /// Rises in as a screen arrives: from 18 points down and 96%, `index` staggers after the first
    /// piece, which waits 120 ms for the old screen to leave. Reduce Motion keeps only the fade.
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
            .scaleEffect(shown || reduceMotion ? 1 : 0.96)
            .offset(y: shown || reduceMotion ? 0 : 18)
            .onAppear {
                let delay = reduceMotion ? 0 : 0.12 + Double(index) * LBOnboard.Dials.stagger
                withAnimation((reduceMotion ? .easeOut(duration: 0.2) : LBMotion.onboard).delay(delay)) { shown = true }
            }
    }
}
