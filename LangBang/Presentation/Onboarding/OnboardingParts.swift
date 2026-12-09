import SwiftUI

// The pieces every onboarding step is built from, drawn on paper: the headline that lands word by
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
            .foregroundStyle(LBColor.paperInk)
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
                .foregroundStyle(word.accent ? LBColor.accent : LBColor.paperInk)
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

/// One pickable row: white on paper, an icon at the front, a check at the end. Picked, it pops,
/// a red tint fills it from the left, its icon turns red, tips and grows, and the check spins in.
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
                        .foregroundStyle(selected ? LBColor.accent : LBColor.paperInk)
                        .rotationEffect(.degrees(selected ? -10 : 0))
                        .scaleEffect(selected ? 1.18 : 1)
                        .animation(LBMotion.onboard, value: selected)
                }
                label
                    .font(.system(size: 17, weight: selected ? .semibold : .medium))
                    .foregroundStyle(LBColor.paperInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let note {
                    Text(note)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(LBColor.paperMuted)
                } else {
                    PickTick(selected: selected)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: height)
            .background { PickFill(selected: selected, shape: shape) }
            .contentShape(shape)
            .opacity(ready ? 1 : 0.55)
        }
        .buttonStyle(PressStyle(scale: 0.98))
        .modifier(Punch(trigger: pops))
        .modifier(Shake(trigger: shakes))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// White, with the pick's red tint growing from the leading edge.
private struct PickFill<S: Shape>: View {
    let selected: Bool
    let shape: S

    var body: some View {
        shape
            .fill(LBColor.paperCard)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(LBColor.accent.opacity(0.12))
                    .scaleEffect(x: selected ? 1 : 0.001, y: 1, anchor: .leading)
                    .animation(LBMotion.tintFill, value: selected)
            }
            .clipShape(shape)
    }
}

/// The check at the end of a picked row, spinning in from 30%.
private struct PickTick: View {
    let selected: Bool

    var body: some View {
        LBIcon.caught.image(20)
            .foregroundStyle(LBColor.accent)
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
                .foregroundStyle(LBColor.paperMuted)
        }
    }
}

/// A topic chip: its kanji, then its name. Picked, the kanji turns red and tips, and the tint fills
/// in from the left. A topic that is not ready shakes when tapped.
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
                    .foregroundStyle(selected ? LBColor.accent : LBColor.paperInk)
                    .rotationEffect(.degrees(selected ? -10 : 0))
                    .scaleEffect(selected ? 1.2 : 1)
                    .animation(LBMotion.onboard, value: selected)
                Text(name)
                    .font(.system(size: 16, weight: selected ? .semibold : .medium))
                    .foregroundStyle(LBColor.paperInk)
            }
            .padding(.horizontal, 18)
            .frame(height: LBOnboard.chip)
            .background { PickFill(selected: selected, shape: Capsule()) }
            .contentShape(Capsule())
            .opacity(ready ? 1 : 0.55)
        }
        .buttonStyle(PressStyle(scale: 0.96))
        .modifier(Punch(trigger: pops))
        .modifier(Shake(trigger: shakes))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// The main button. Awake, it is red glass and moves on; asleep (nothing picked yet) it is gray,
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

/// The main button's look: a red glass pill, 56 tall. Asleep, it is the flat paper fill.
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
            .background {
                // Gray through Liquid Glass reads dark on paper, so only the awake button is glass.
                if isEnabled {
                    Capsule().fill(LBColor.accent).glassEffect(cornerRadius: height / 2, tint: LBColor.accent)
                } else {
                    Capsule().fill(LBColor.paperFill)
                }
            }
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(LBMotion.press, value: configuration.isPressed)
            .animation(.easeOut(duration: 0.25), value: isEnabled)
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

/// The back button on the paper fill, the track filling red as the screens go by, and the flame at its end
/// warming from gray to red in step. The flame pops once on each new screen.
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
                    .foregroundStyle(LBColor.paperInk)
                    .frame(width: LBOnboard.back, height: LBOnboard.back)
                    .background(LBColor.paperFill, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(PressStyle(scale: 0.92))
            .accessibilityLabel(OnboardingCopy.back)
            .accessibilityIdentifier("back")
            Capsule()
                .fill(LBColor.paperFill)
                .frame(height: LBOnboard.track)
                .overlay(alignment: .leading) {
                    // The fill grows by scale from the leading edge, so the bar animates on transform.
                    Capsule()
                        .fill(LBColor.accent)
                        .scaleEffect(x: max(0.06, progress), y: 1, anchor: .leading)
                }
                .clipShape(Capsule())
                .animation(LBMotion.bangFly, value: progress)
                .accessibilityElement()
                .accessibilityLabel("Progress")
                .accessibilityValue(Text(Double(progress), format: .percent.precision(.fractionLength(0))))
            LBIcon.streak.image(LBOnboard.flame)
                .foregroundStyle(LBColor.paperMuted.mix(with: LBColor.accent, by: Double(progress)))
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
