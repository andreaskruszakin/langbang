import SwiftUI

/// Ready: two red card backs with the ¡! mark, the top one tilted, and the plan read back under
/// them. "Bang" (the dock's button sets `flow.flipping`) turns the top card over to the first word's
/// small card, then `onFinish` hands over to the feed, which opens on that word's new-word card.
/// Under Reduce Motion the card cross-fades.
struct ReadyStep: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let flow: OnboardingFlow
    let onFinish: () -> Void
    @State private var angle: Double = 0

    var body: some View {
        OnboardingPage(title: OnboardingCopy.Ready.title, subtitle: OnboardingCopy.Ready.subtitle) {
            VStack(spacing: 0) {
                deal
                    .frame(height: 250)
                plan
            }
        }
        .task(id: flow.flipping) {
            if flow.flipping { await flip() }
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
            FlipCard(angle: angle, still: reduceMotion) {
                CardBack(deep: false)
            } face: {
                if let first = firstWord {
                    MiniWordCard(word: first.word, level: 1, clipID: first.clipID, isNew: true)
                        .frame(width: LBOnboard.cardBack.width)
                }
            }
            .rotationEffect(.degrees(-6))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(angle < 90 ? "Your first word, face down" : firstWord.map { "\($0.word.written), \($0.word.shortMeaning)" } ?? "")
    }

    private var plan: some View {
        VStack(spacing: 0) {
            row(OnboardingCopy.Ready.learning, app.languageName(flow.language))
            row(OnboardingCopy.Ready.startingFrom, flow.levelChoice.map(OnboardingCopy.level) ?? OnboardingCopy.level(.fewWords))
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

    /// Turns the card, lets the word sit for a beat, then opens the feed. With no word to show
    /// (every clip already known), it goes straight on.
    private func flip() async {
        guard firstWord != nil else {
            onFinish()
            return
        }
        withAnimation(reduceMotion ? .easeOut(duration: 0.3) : LBMotion.flip) { angle = 180 }
        try? await Task.sleep(for: .milliseconds(1300))
        guard !Task.isCancelled else { return }
        onFinish()
    }
}

/// A red card back: the ¡! mark inside a thin inset frame. `deep` is the one underneath.
private struct CardBack: View {
    let deep: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: LBOnboard.cardBackCorner, style: .continuous)
        BangMark(size: 78, color: LBColor.onAccent)
            .opacity(deep ? 0 : 1)
            .frame(width: LBOnboard.cardBack.width, height: LBOnboard.cardBack.height)
            .background(deep ? LBColor.cardBackDeep : LBColor.accent, in: shape)
            .overlay {
                // Concentric with the card: its corner minus the 7 point inset.
                RoundedRectangle(cornerRadius: LBOnboard.cardBackCorner - 7, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.28), lineWidth: 2)
                    .padding(7)
                    .opacity(deep ? 0 : 1)
            }
            .shadow(color: deep ? .clear : LBColor.accent.opacity(0.3), radius: 16, y: 12)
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
