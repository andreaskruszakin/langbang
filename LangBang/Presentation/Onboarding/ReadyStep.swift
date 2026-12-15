import SwiftUI

/// Ready: two red card backs with the real mark, the top one tilted, and the plan read back under
/// them. A light sweeps once across the top card as it arrives. A tap on the card or the last
/// button (`ReadyButton`) turns the top card over to the first word's small card, which grows to 110%, and Bang says what
/// the word means. "Start watching" then opens the feed on that word's new-word card. Under Reduce
/// Motion the card cross-fades and the light stays off.
struct ReadyStep: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let flow: OnboardingFlow

    var body: some View {
        QuestionPage(title: OnboardingCopy.Ready.title) {
            VStack(spacing: 0) {
                deal
                    .frame(height: 226)
                    .onboardingRise(1)
                plan
                    .onboardingRise(2)
            }
        }
        .onChange(of: flow.flipped) { _, flipped in
            guard flipped else { return }
            flow.act(.hop)
            if let first = firstWord {
                flow.say(OnboardingCopy.Ready.flipped(word: first.word.written, meaning: first.word.cardMeaning(in: nil)))
            }
        }
    }

    /// The first round's plan, made the way the feed will make it, so the card turned over here is
    /// the card the feed opens on.
    private var firstWord: (word: Word, clipID: String?)? {
        let plan = RoundPlanner.plan(clips: app.library.clipOrder(for: flow.topics), words: app.library.words,
                                     levels: app.levelOf, watched: app.watched)
        guard let id = plan.newWords.first, let word = app.library.words[id] else { return nil }
        return (word, plan.opening?.id)
    }

    private var deal: some View {
        ZStack {
            CardBack(deep: true)
                .rotationEffect(.degrees(5))
                .offset(x: 26, y: 8)
            FlipCard(angle: flow.flipped ? 180 : 0, still: reduceMotion) {
                CardBack(deep: false)
            } face: {
                if let first = firstWord, let content = app.card(for: first.word.id) {
                    WordCardFace(content: content, size: .small)
                        .fitted(LBOnboard.cardBack.width / LBCard.Size.small.width)
                }
            }
            .scaleEffect(flow.flipped ? 1.1 : 1)
            .rotationEffect(.degrees(flow.flipped ? -2 : -6))
            .animation(reduceMotion ? .easeOut(duration: 0.3) : LBMotion.flip, value: flow.flipped)
        }
        .onGeometryChange(for: CGPoint.self) { proxy in
            let frame = proxy.frame(in: .named(OnboardingSpace.name))
            return CGPoint(x: frame.midX, y: frame.midY)
        } action: { flow.readyCard = $0 }
        // The card turns over under a tap too, the way a card on a table would.
        .contentShape(Rectangle())
        .onTapGesture { flow.turnCard(charged: 0.4) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(!flow.flipped ? "Your first word, face down"
                            : firstWord.map { "\($0.word.written), \($0.word.cardMeaning(in: nil))" } ?? "")
        .accessibilityAddTraits(flow.flipped ? [] : .isButton)
        .accessibilityIdentifier("ready-card")
    }

    private var plan: some View {
        VStack(spacing: 0) {
            row(OnboardingCopy.Ready.learning, app.languageName(flow.language))
            row(OnboardingCopy.Ready.startingFrom, OnboardingCopy.level(flow.levelChoice ?? .fewWords))
            row(OnboardingCopy.Ready.eachDay, OnboardingCopy.Daily.detail(flow.goal))
            row(OnboardingCopy.Ready.reminder, flow.reminderOn ? flow.reminder.label : OnboardingCopy.Ready.noReminder)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 6)
        .background(LBColor.paperCard, in: RoundedRectangle(cornerRadius: LBOnboard.smallCorner, style: .continuous))
    }

    /// A property row: the label in the second gray, the value in near-black.
    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(label)
                .foregroundStyle(LBColor.paperMuted)
                .frame(width: 116, alignment: .leading)
            Text(value)
                .font(.system(size: 15.5, weight: .medium))
                .foregroundStyle(LBColor.paperInk)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 15.5))
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }
}

/// The last button. Held, it fills from the left for up to 1.2 seconds while the screen trembles
/// and the buzz climbs (Rise). Let go, it throws 16 to 50 small bangs from the card, more the longer
/// the hold, and the card turns over with a thud. A quick tap works and throws the small burst.
/// Then it reads "Start watching" and opens the feed. VoiceOver gets one action for each.
struct ReadyButton: View {
    let flow: OnboardingFlow
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var height = LBOnboard.button
    @State private var held: Date?
    @State private var charge: CGFloat = 0

    var body: some View {
        Text(flow.flipped ? OnboardingCopy.Ready.start : OnboardingCopy.Ready.button)
            .font(.system(size: 18, weight: .bold))
            .tracking(-0.18)
            .foregroundStyle(LBColor.onAccent)
            .contentTransition(.opacity)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background {
                Capsule()
                    .fill(LBColor.accent)
                    .overlay(alignment: .leading) {
                        Rectangle()
                            .fill(Color.black.opacity(0.24))
                            .scaleEffect(x: charge, y: 1, anchor: .leading)
                    }
                    .clipShape(Capsule())
            }
            .glassEffect(cornerRadius: height / 2, tint: LBColor.accent)
            .contentShape(Capsule())
            .scaleEffect(held == nil ? 1 : 0.97)
            .animation(LBMotion.press, value: held == nil)
            .animation(.easeOut(duration: 0.2), value: flow.flipped)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in press() }
                    .onEnded { _ in release() }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(flow.flipped ? OnboardingCopy.Ready.start : OnboardingCopy.Ready.button)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { flow.flipped ? start() : turn(after: 0.4) }
            .accessibilityIdentifier(flow.flipped ? "start-watching" : "start")
            .onDisappear {
                Haptics.stopRise()
                flow.trembling = false
            }
    }

    private func press() {
        guard held == nil else { return }
        held = .now
        guard !flow.flipped else { return }
        Haptics.startRise()
        flow.trembling = !reduceMotion
        withAnimation(.linear(duration: 1.2)) { charge = 1 }
    }

    private func release() {
        guard let start = held else { return }
        held = nil
        if flow.flipped {
            self.start()
        } else {
            turn(after: min(1, Date.now.timeIntervalSince(start) / 1.2))
        }
    }

    /// The card turns; `charge` (0...1) sets how many small bangs fly.
    private func turn(after charged: Double) {
        guard !flow.flipped else { return }
        withAnimation(.easeOut(duration: 0.15)) { charge = 0 }
        flow.turnCard(charged: charged)
    }

    private func start() {
        OnboardHaptic.baBang.play()
        flow.act(.talk)
        onFinish()
    }
}

/// A red card back: the real mark in white inside a thin inset frame. `deep` is the one underneath.
/// The top card catches one sweep of light as it arrives.
private struct CardBack: View {
    let deep: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var swept = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: LBOnboard.cardBackCorner, style: .continuous)
        ZStack {
            shape.fill(deep ? LBColor.cardBackDeep : LBColor.accent)
            if !deep {
                // Concentric with the card: its corner minus the 7 point inset.
                RoundedRectangle(cornerRadius: LBOnboard.cardBackCorner - 7, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.28), lineWidth: 2)
                    .padding(7)
                BangMark(height: 92, color: LBColor.onAccent)
                if !reduceMotion {
                    LinearGradient(colors: [.white.opacity(0), .white.opacity(0.35), .white.opacity(0)],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: 70)
                        .rotationEffect(.degrees(20))
                        .offset(x: swept ? LBOnboard.cardBack.width : -LBOnboard.cardBack.width)
                        .clipShape(shape)
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(width: LBOnboard.cardBack.width, height: LBOnboard.cardBack.height)
        .clipShape(shape)
        .shadow(color: deep ? .clear : LBColor.accent.opacity(0.3), radius: 16, y: 12)
        .onAppear {
            guard !deep, !reduceMotion else { return }
            withAnimation(LBMotion.sheen) { swept = true }
        }
    }
}

/// A card that turns over on its vertical axis. Animating `angle` from 0 to 180 shows the back
/// until it is edge on, then the face. Conforms to `Animatable` so the switch happens on the frame
/// the card is edge on, not at the start of the animation. `still` (Reduce Motion) cross-fades
/// the two in place instead.
private struct FlipCard<Back: View, Face: View>: View, Animatable {
    var angle: Double
    let still: Bool
    @ViewBuilder let back: Back
    @ViewBuilder let face: Face

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        let turned = angle / 180
        ZStack {
            back.opacity(still ? 1 - turned : (angle < 90 ? 1 : 0))
            face
                .rotation3DEffect(.degrees(still ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                .opacity(still ? turned : (angle < 90 ? 0 : 1))
        }
        .rotation3DEffect(.degrees(still ? 0 : angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
    }
}
