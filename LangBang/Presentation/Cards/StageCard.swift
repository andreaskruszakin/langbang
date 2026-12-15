import SwiftUI

/// A large card that has the stage (CARDS.md, "What moves"). It arrives one of two ways: dealt from a
/// deck off the bottom right, face down and spinning once, then turned over; or risen from below face
/// up. It sways with the phone, turns over on a tap, goes where a finger carries it, can charge up
/// face down before it changes status, flash, and settle into the hand. Its shadow lies on the table under it, outside the
/// card's 3D turn, so a card on its edge never cuts through it.
///
/// The moment that owns it drives it by value: bump `turns` to turn it over, set `charging` while it
/// trembles on its back, bump `flash`, set `taken` to send it to `takeTo`. With the cards still
/// (Reduce Motion) it fades in where it rests and a turn swaps the face.
struct StageCard: View {
    enum Arrival { case deal, rise }

    let content: CardContent
    var arrival: Arrival = .deal
    var countdown: CGFloat?
    var onHear: (() -> Void)?
    /// Bumped by the moment to turn the card over; a tap on the card turns it too.
    var turns = 0
    var charging: CardStatus?
    var flash = 0
    var taken = false
    /// Where the card flies when taken, from its resting centre.
    var takeTo: CGSize = .zero
    /// The face came round at the end of a turn: the card speaks, the countdown starts.
    var onFaceUp: () -> Void = {}
    /// The ladder's newest icon pops, for a card that just turned into its status.
    var fresh = false

    @Environment(\.cardsStill) private var still
    @Environment(\.cardFace) private var face
    @State private var faceUp = false
    @State private var turned = 0
    @State private var settled = false
    /// The flight's three parts run on their own curves: across, up with a little overshoot, and the spin.
    @State private var flown = false
    @State private var risen = false
    @State private var spun = false
    @State private var landed = false
    @State private var lifted = false
    @State private var shown = false
    @State private var flashing = false
    @State private var trembling = false
    /// A finger carries the card: how far from rest, and whether it is off the table.
    @State private var carried: CGSize = .zero
    @State private var held = false

    private let size = LBCard.Size.large

    var body: some View {
        ZStack {
            tableShadow
            TiltReader(active: !taken) { tilt in
                card(tilt: still ? CardFinish.stillTilt : leaning(tilt))
            }
            RoundedRectangle(cornerRadius: 40, style: .continuous)
                .fill(.white)
                .padding(-20)
                .opacity(flashing ? 0.85 : 0)
                .allowsHitTesting(false)
        }
        .frame(width: size.width, height: size.height)
        .scaleEffect(held ? LBCard.heldScale : 1)
        .offset(carried)
        .gesture(carry)
        .scaleEffect(taken && !still ? LBFeed.stampHeight / size.height : 1)
        .offset(taken && !still ? takeTo : .zero)
        .animation(still ? nil : LBMotion.cardTake, value: taken)
        .opacity(taken ? 0 : (shown ? 1 : 0))
        .animation(still ? LBMotion.press : .easeOut(duration: 0.12).delay(LBCard.Time.take - 0.12), value: taken)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stage-card")
        .accessibilityValue(!landed ? "flying" : settled && faceUp ? "face up" : "face down")
        .onAppear(perform: arrive)
        .onChange(of: turns) { _, _ in turn() }
        .onChange(of: flash) { _, _ in flashOnce() }
        // A card taken while it is carried leaves from its resting place, so the flight lands.
        .onChange(of: taken) { _, taken in if taken { (carried, held) = (.zero, false) } }
        .onChange(of: charging) { _, new in
            guard !still else { return }
            withAnimation(new == nil ? LBMotion.press : .linear(duration: 0.09).repeatForever(autoreverses: true)) {
                trembling = new != nil
            }
        }
    }

    // MARK: The card

    private func card(tilt: CGPoint) -> some View {
        // The flight and the spin wrap the turn; the turn wraps the sway.
        turning(tilt: tilt)
            .scaleEffect(trembling ? 1.05 : (charging != nil ? 1.03 : 1))
            .rotationEffect(.degrees(trembling ? -0.8 : (charging != nil ? -3.2 : 0)))
            .rotationEffect(.degrees(spun ? 0 : 360 + 24))
            .scaleEffect(risen ? 1 : (arrival == .rise ? 0.3 : 0.45))
            .offset(y: risen ? 0 : (arrival == .rise ? 250 : 560))
            .offset(x: flown ? 0 : 250)
            .onTapGesture {
                guard settled, charging == nil, !taken else { return }
                turned += 1
                performTurn()
            }
    }

    private func turning(tilt: CGPoint) -> some View {
        let sign: Double = faceUp ? 1 : -1
        return KeyframeAnimator(initialValue: TurnPose(), trigger: turned) { pose in
            let base: Double = faceUp ? 0 : 180
            let pull = pulled
            let angle = still ? base : base + pose.angle + (settled ? tilt.x * LBCard.sway * 0.5 + pull.x * LBCard.carryTurn : 0)
            let showsFront = cos(angle * .pi / 180) >= 0
            ZStack {
                WordCardBack(size: size, charged: charging)
                    .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                    .opacity(showsFront ? 0 : 1)
                WordCardFace(content: content, size: size, tilt: tilt, countdown: countdown, onHear: onHear, fresh: fresh)
                    .opacity(showsFront ? 1 : 0)
                    .allowsHitTesting(showsFront)
            }
            .overlay {
                LinearGradient(colors: [.black.opacity(0.95), .black.opacity(0.4)], startPoint: UnitPoint(x: 0, y: 0.4),
                               endPoint: UnitPoint(x: 1, y: 0.6))
                    .clipShape(RoundedRectangle(cornerRadius: size.corner, style: .continuous))
                    .opacity(pose.shade)
                    .allowsHitTesting(false)
            }
            .rotation3DEffect(.degrees(settled && !still ? -tilt.y * LBCard.sway * 0.3 - pull.y * LBCard.carryTurn * 0.7 : 0),
                              axis: (x: 1, y: 0, z: 0), perspective: LBCard.perspective)
            .rotationEffect(.degrees(LBCard.restLean + pose.lean))
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: LBCard.perspective)
            .scaleEffect(pose.scale)
            .overlay { edge(angle: angle, scale: pose.scale) }
        } keyframes: { _ in
            // Lift 0 to 18%, turn to 9 degrees past flat by 70%, back through 3 the other way by 87%,
            // rest at 100%, each step on the turn's curve.
            let t = LBCard.Time.turn
            let curve = LBMotion.turnCurve
            KeyframeTrack(\.angle) {
                MoveKeyframe(180 * sign)
                LinearKeyframe(180 * sign, duration: t * 0.18, timingCurve: curve)
                LinearKeyframe(-9 * sign, duration: t * 0.52, timingCurve: curve)
                LinearKeyframe(3 * sign, duration: t * 0.17, timingCurve: curve)
                LinearKeyframe(0, duration: t * 0.13, timingCurve: curve)
            }
            KeyframeTrack(\.lean) {
                LinearKeyframe(-2 * sign, duration: t * 0.18, timingCurve: curve)
                LinearKeyframe(1 * sign, duration: t * 0.52, timingCurve: curve)
                LinearKeyframe(0, duration: t * 0.3, timingCurve: curve)
            }
            KeyframeTrack(\.scale) {
                LinearKeyframe(1.07, duration: t * 0.18, timingCurve: curve)
                LinearKeyframe(1.09, duration: t * 0.52, timingCurve: curve)
                LinearKeyframe(0.985, duration: t * 0.17, timingCurve: curve)
                LinearKeyframe(1, duration: t * 0.13, timingCurve: curve)
            }
            KeyframeTrack(\.shade) {
                LinearKeyframe(0.06, duration: t * 0.18, timingCurve: curve)
                LinearKeyframe(0.28, duration: t * 0.3, timingCurve: curve)
                LinearKeyframe(0.07, duration: t * 0.3, timingCurve: curve)
                LinearKeyframe(0, duration: t * 0.22, timingCurve: curve)
            }
        }
    }

    /// The card's cream edge, seen for the frames it is side-on: a strip as wide as the card is thick,
    /// standing where the long side has turned to.
    @ViewBuilder private func edge(angle: Double, scale: CGFloat) -> some View {
        let radians = angle * .pi / 180
        let side = abs(sin(radians))
        if side > 0.6, !still {
            Rectangle()
                .fill(face == .dark ? Color(white: 0.2) : LBColor.cardEdge)
                .frame(width: LBCard.thickness * side * scale, height: (size.height - 40) * scale)
                .offset(x: size.width / 2 * cos(radians) * scale * (sin(radians) > 0 ? -1 : 1))
                .allowsHitTesting(false)
        }
    }

    /// The shadow on the table. It stays put while the card turns, and slides down, spreads and fades
    /// while the card is in the air.
    private var tableShadow: some View {
        RoundedRectangle(cornerRadius: 30, style: .continuous)
            .fill(LBColor.cardShadow)
            .frame(width: size.width - 32, height: size.height - 18)
            .blur(radius: 22)
            .offset(x: flown ? 0 : 250, y: 17 + (lifted || held ? 12 : 0))
            .scaleEffect(lifted || held ? 1.066 : 1)
            .opacity(!landed && !flown ? 0 : (lifted || held ? 0.6 : 1))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: Carrying

    /// A finger carries the card: it lifts off the table, follows the finger and leans the way it is
    /// pulled, so its finish catches the light from every side. Let go and it springs home. Ten points
    /// of travel start it, so a tap still turns the card and the hear button still works.
    private var carry: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged { value in
                guard settled, charging == nil, !taken else { return }
                if !held {
                    CardHaptic.tick.play()
                    withAnimation(LBMotion.press) { held = true }
                }
                carried = value.translation
            }
            .onEnded { _ in
                guard held else { return }
                CardHapticTrace.shared.mark("carried\(Int(hypot(carried.width, carried.height)))")
                CardHapticTrace.shared.mark("dropped")
                withAnimation(LBMotion.cardDrop) { (carried, held) = (.zero, false) }
            }
    }

    /// How hard the card is pulled, from -1 to 1 each way: full at `LBCard.carryReach` from rest.
    private var pulled: CGPoint {
        CGPoint(x: max(-1, min(1, carried.width / LBCard.carryReach)),
                y: max(-1, min(1, carried.height / LBCard.carryReach)))
    }

    /// The phone's tilt with the pull added, kept inside the range the finish is drawn for.
    private func leaning(_ tilt: CGPoint) -> CGPoint {
        CGPoint(x: max(-1, min(1, tilt.x + pulled.x)), y: max(-1, min(1, tilt.y + pulled.y)))
    }

    // MARK: What happens

    private func arrive() {
        if still {
            (faceUp, flown, risen, spun, landed, settled) = (true, true, true, true, true, true)
            withAnimation(.easeOut(duration: 0.3)) { shown = true }
            onFaceUp()
            return
        }
        switch arrival {
        case .deal:
            shown = true
            CardHaptic.whoosh.play()
            let flight = LBCard.Time.flight
            withAnimation(.timingCurve(0.2, 0.7, 0.3, 1, duration: flight)) { flown = true }
            withAnimation(.timingCurve(0.3, 1.45, 0.5, 1, duration: flight)) { risen = true }
            withAnimation(.timingCurve(0.2, 0.8, 0.3, 1, duration: flight)) { spun = true }
            Task {
                try? await Task.sleep(for: .seconds(flight))
                landed = true
                CardHapticTrace.shared.mark("landed")
                try? await Task.sleep(for: .seconds(LBCard.Time.turnDelay))
                turned += 1
                performTurn()
            }
        case .rise:
            (faceUp, flown, spun, landed, settled) = (true, true, true, true, true)
            withAnimation(LBMotion.cardArrive) { shown = true; risen = true }
        }
    }

    private func turn() {
        guard !taken else { return }
        turned += 1
        performTurn()
    }

    /// Turns the card over from whichever side is up. The face coming round thuds about halfway; a
    /// card that ends face up tells the moment so.
    private func performTurn() {
        let toFront = !faceUp
        settled = false
        if still {
            faceUp = toFront
            settled = true
            if toFront { onFaceUp() }
            return
        }
        faceUp = toFront
        if !toFront { CardHaptic.tick.play() }
        withAnimation(LBMotion.cardShadow) { lifted = true }
        Task {
            try? await Task.sleep(for: .seconds(LBCard.Time.lift))
            withAnimation(LBMotion.cardShadow) { lifted = false }
        }
        Task {
            try? await Task.sleep(for: .seconds(LBCard.Time.turn * 0.48))
            if toFront { CardHaptic.thud.play() }
            try? await Task.sleep(for: .seconds(LBCard.Time.turn * 0.52))
            settled = true
            if toFront { CardHapticTrace.shared.mark("faceUp"); onFaceUp() }
        }
    }

    private func flashOnce() {
        guard !still else { return }
        withAnimation(.easeOut(duration: 0.1)) { flashing = true }
        Task {
            try? await Task.sleep(for: .milliseconds(100))
            withAnimation(.easeOut(duration: 0.4)) { flashing = false }
        }
    }
}

/// Where a turning card is between its two sides, as offsets from rest: the angle from the side it is
/// turning to, its lean, its lift and how much of the light its face has lost.
private struct TurnPose {
    var angle: Double = 0
    var lean: Double = 0
    var scale: CGFloat = 1
    var shade: Double = 0
}
