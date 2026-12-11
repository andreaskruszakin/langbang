import SwiftUI

/// Bang, onboarding's host (ONBOARDING.md, "Bang is the host"): one view for the whole flow, drawn
/// above the screens, so he stays while the screen under him changes and flies between his places
/// on a spring. On question screens his line sits in a white bubble to his right and pops when it
/// changes. Tapping him gets a hop and one of three lines.
///
/// On Hello he is the glass Bang inside the screen, bending the pills behind him, so this view is
/// hidden there and flies out from the same spot. Reduce Motion: he stands still, the bubble swaps
/// its line without the pop, and a move between places is a fade.
struct OnboardingHost: View {
    let flow: OnboardingFlow
    let width: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var bubbleText: CGFloat = 15.5

    private struct Spot: Equatable {
        let centre: CGPoint
        let size: CGFloat
        let tilt: Double
        let shown: Bool
    }

    var body: some View {
        let spot = spot(flow.bangPlace)
        Color.clear
            .overlay(alignment: .topLeading) {
                bubble
                    .frame(width: max(0, width - LBOnboard.Place.bubbleLeading - LBOnboard.Place.bubbleTrailing),
                           alignment: .leading)
                    .position(x: LBOnboard.Place.bubbleLeading
                                + (width - LBOnboard.Place.bubbleLeading - LBOnboard.Place.bubbleTrailing) / 2,
                              y: LBOnboard.Place.bang.y)
                    .opacity(flow.bangPlace == .question ? 1 : 0)
                    .animation(.easeOut(duration: 0.2), value: flow.bangPlace)
            }
            .overlay(alignment: .topLeading) {
                Button {
                    OnboardHaptic.tick.play()
                    if flow.bangPlace == .question {
                        flow.poke()
                    } else {
                        flow.act(.hop)
                        flow.burst(at: spot.centre, pieces: 8)
                    }
                } label: {
                    BangCharacter(cue: flow.cue, size: spot.size, spinning: flow.bangPlace == .building,
                                  bobbing: flow.bangPlace != .news, still: reduceMotion || !spot.shown)
                        .rotationEffect(.degrees(spot.tilt))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(width: spot.size, height: spot.size)
                .position(spot.centre)
                .opacity(spot.shown ? 1 : 0)
                .allowsHitTesting(spot.shown)
                .animation(reduceMotion ? .easeOut(duration: 0.25) : LBMotion.bangFly, value: spot)
                .accessibilityLabel(OnboardingCopy.bang)
                .accessibilityIdentifier("bang")
                .accessibilityHidden(!spot.shown)
            }
    }

    private func spot(_ place: OnboardingFlow.BangPlace) -> Spot {
        let at = LBOnboard.Place.self
        switch place {
        case .hello:
            return Spot(centre: CGPoint(x: width / 2, y: at.helloBang), size: at.helloBangSize, tilt: 0, shown: false)
        case .question:
            return Spot(centre: at.bang, size: LBOnboard.Dials.bang, tilt: 0, shown: true)
        case .news:
            return Spot(centre: CGPoint(x: width + at.newsBang.x, y: at.newsBang.y), size: at.newsBangSize,
                        tilt: at.newsTilt, shown: true)
        case .building:
            return Spot(centre: CGPoint(x: width / 2, y: at.buildingBang), size: at.buildingBangSize, tilt: 0,
                        shown: true)
        }
    }

    /// Bang's line in a white bubble with a small tail toward him, as tall as its text. Three lines
    /// at most fit between the headline and the first row, so past that the type shrinks.
    private var bubble: some View {
        Text(flow.line)
            .font(.system(size: bubbleText, weight: .medium))
            .lineSpacing(1)
            .foregroundStyle(LBColor.paperInk)
            .lineLimit(3)
            .minimumScaleFactor(0.75)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(LBColor.paperCard)
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(LBColor.paperCard)
                            .frame(width: 12, height: 12)
                            .rotationEffect(.degrees(45))
                            .offset(x: -5)
                    }
            }
            // A phase animator ends on its first phase, so the bubble always comes back to rest;
            // a spring keyframe stops at its duration and can leave it mid-overshoot.
            .phaseAnimator([1.0, 0.0], trigger: reduceMotion ? 0 : flow.lineCount) { content, pop in
                content
                    .scaleEffect(0.86 + 0.14 * pop, anchor: .leading)
                    .rotationEffect(.degrees(-2 * (1 - pop)), anchor: .leading)
                    .opacity(0.4 + 0.6 * min(pop, 1))
            } animation: { pop in
                pop == 0 ? .linear(duration: 0.001) : .spring(duration: 0.34, bounce: 0.4)
            }
            .accessibilityIdentifier("bang-line")
    }
}

/// Bang's body: the glossy mark, a soft shadow under him, the bob at rest, the spin on Building and
/// the one-off moves (talk, hop, no). One clock drives all of it, so a move is a transform each
/// frame and nothing is laid out again. Sizes in the moves are the mock's, for a 64 point Bang,
/// and scale with him.
private struct BangCharacter: View {
    let cue: OnboardingFlow.BangCue
    let size: CGFloat
    let spinning: Bool
    let bobbing: Bool
    let still: Bool
    @State private var started: Date?
    /// True for the 0.6 seconds a move plays. Flipped back by a timer: the timeline only rebuilds
    /// when state changes, so a clock check alone left Bang at full frame rate for good.
    @State private var moving = false
    @State private var settle: Task<Void, Never>?

    var body: some View {
        TimelineView(.animation(minimumInterval: playing ? nil : 1.0 / 30, paused: still)) { context in
            let now = context.date
            let k = size / 64
            let pose = still ? BangPose() : BangPose.at(cue.move, since: started.map { now.timeIntervalSince($0) })
            let rest = bobbing && !still ? BangPose.bob(now.timeIntervalSinceReferenceDate) : 0
            let turn = spinning && !still ? BangPose.spin(now.timeIntervalSinceReferenceDate) : 0
            ZStack {
                Ellipse()
                    .fill(Color.black.opacity(0.18))
                    .frame(width: 36 * k, height: 7 * k)
                    .blur(radius: 3 * k)
                    .scaleEffect(1 - 0.2 * rest)
                    .opacity(1 - 0.35 * rest)
                    .offset(y: 30.5 * k)
                BangFigure(clap: pose.clap)
                    .scaleEffect(x: pose.sx, y: pose.sy)
                    .rotationEffect(.degrees(pose.turn + turn))
                    .offset(x: pose.x * k, y: pose.y * k)
                    .rotationEffect(.degrees(-2 * rest))
                    .offset(y: -4 * k * rest)
            }
        }
        .onChange(of: cue) { _, _ in
            guard !still else { return }
            started = .now
            moving = true
            settle?.cancel()
            settle = Task {
                try? await Task.sleep(for: .milliseconds(600))
                guard !Task.isCancelled else { return }
                moving = false
            }
        }
        .onDisappear { settle?.cancel() }
    }

    /// Full frame rate while a move plays; the bob is slow enough for 30.
    private var playing: Bool { spinning || moving }
}

/// One frame of a move: offsets in the mock's points, scale, turn in degrees, and how far apart
/// the two bangs are (the clap).
struct BangPose {
    var x: CGFloat = 0
    var y: CGFloat = 0
    var sx: CGFloat = 1
    var sy: CGFloat = 1
    var turn: Double = 0
    var clap: Double = 0

    /// The mock's keyframes. Talk parts and closes the bangs twice in half a second; hop squashes,
    /// rises 16 and lands; no shakes the head. Each segment eases on the mock's own curve.
    static func at(_ move: OnboardingFlow.BangMove, since elapsed: TimeInterval?) -> BangPose {
        guard let elapsed else { return BangPose() }
        let (duration, curve, frames): (Double, UnitCurve, [(Double, BangPose)]) = switch move {
        case .talk:
            (0.5, .easeInOut, [(0, BangPose()), (0.25, BangPose(clap: 1)), (0.5, BangPose()),
                               (0.75, BangPose(clap: 1)), (1, BangPose())])
        case .hop:
            (0.54, .bezier(startControlPoint: UnitPoint(x: 0.3, y: 1.3), endControlPoint: UnitPoint(x: 0.5, y: 1)),
             [(0, BangPose()), (0.18, BangPose(y: 5, sx: 1.16, sy: 0.8)),
              (0.48, BangPose(y: -16, sx: 0.9, sy: 1.14, turn: -9)), (0.76, BangPose(y: 2, sx: 1.07, sy: 0.94)),
              (1, BangPose())])
        case .no:
            (0.4, .easeInOut, [(0, BangPose()), (0.2, BangPose(x: -5, turn: -6)), (0.4, BangPose(x: 5, turn: 6)),
                               (0.6, BangPose(x: -5, turn: -6)), (0.8, BangPose(x: 5, turn: 6)), (1, BangPose())])
        }
        let u = elapsed / duration
        guard u > 0, u < 1, let end = frames.firstIndex(where: { $0.0 >= u }), end > 0 else { return BangPose() }
        let (t0, from) = frames[end - 1]
        let (t1, to) = frames[end]
        let e = curve.value(at: (u - t0) / (t1 - t0))
        return BangPose(x: from.x + (to.x - from.x) * e, y: from.y + (to.y - from.y) * e,
                        sx: from.sx + (to.sx - from.sx) * e, sy: from.sy + (to.sy - from.sy) * e,
                        turn: from.turn + (to.turn - from.turn) * e, clap: from.clap + (to.clap - from.clap) * e)
    }

    /// How far up the bob is, 0 to 1 and back over 3.4 seconds.
    static func bob(_ seconds: TimeInterval) -> CGFloat {
        CGFloat(0.5 - 0.5 * cos(2 * .pi * seconds / 3.4))
    }

    /// One turn each 1.15 seconds, slow to start and slow to stop.
    static func spin(_ seconds: TimeInterval) -> Double {
        let phase = (seconds / 1.15).truncatingRemainder(dividingBy: 1)
        return 360 * UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.7, y: 0), endControlPoint: UnitPoint(x: 0.2, y: 1))
            .value(at: phase)
    }
}

/// The bursts of small bangs: red, near-black and a light red, thrown 90 to 320 points from one
/// point with a random spin, gone in about a second. Reduce Motion throws none.
struct OnboardingBursts: View {
    let bursts: [OnboardingFlow.Burst]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            if !reduceMotion {
                ForEach(bursts) { burst in
                    ForEach(0..<burst.pieces, id: \.self) { index in
                        ThrownBang(piece: ThrownBang.Piece(burst: burst.id, index: index))
                            .position(burst.origin)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct ThrownBang: View {
    struct Piece {
        let end: CGSize
        let spin: Double
        let scale: CGFloat
        let duration: Double
        let color: Color

        /// The mock's ranges, from a seed, so a still shows the same burst every time.
        init(burst: Int, index: Int) {
            var random = PieceRandom(seed: UInt64(burst &* 7919 &+ index &* 104_729))
            let angle = random.next() * 2 * .pi
            let distance = 90 + random.next() * 230
            end = CGSize(width: cos(angle) * distance, height: sin(angle) * distance - 60)
            spin = random.next() * 720 - 360
            scale = 0.7 + random.next() * 1.1
            duration = 0.65 + random.next() * 0.45
            color = [LBColor.accent, LBColor.accent, LBColor.paperInk, LBColor.burstLight][index % 4]
        }
    }

    let piece: Piece
    @State private var thrown = false
    @State private var gone = false

    var body: some View {
        SmallBang()
            .fill(piece.color)
            .frame(width: 9, height: 22)
            .scaleEffect(thrown ? piece.scale : 0.3)
            .rotationEffect(.degrees(thrown ? piece.spin : 0))
            .offset(thrown ? piece.end : .zero)
            .opacity(gone ? 0 : 1)
            .onAppear {
                withAnimation(.timingCurve(0.1, 0.7, 0.3, 1, duration: piece.duration)) { thrown = true }
                withAnimation(.linear(duration: piece.duration * 0.25).delay(piece.duration * 0.75)) { gone = true }
            }
    }
}

/// One small bang: a bar that narrows downward, rounded on top, and a dot under it.
private struct SmallBang: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        var path = Path()
        let bar = CGRect(x: rect.minX, y: rect.minY, width: w, height: rect.height * 13 / 22)
        path.move(to: CGPoint(x: bar.minX, y: bar.minY + 4))
        path.addQuadCurve(to: CGPoint(x: bar.minX + 4, y: bar.minY), control: CGPoint(x: bar.minX, y: bar.minY))
        path.addLine(to: CGPoint(x: bar.maxX - 4, y: bar.minY))
        path.addQuadCurve(to: CGPoint(x: bar.maxX, y: bar.minY + 4), control: CGPoint(x: bar.maxX, y: bar.minY))
        path.addLine(to: CGPoint(x: bar.minX + w * 0.72, y: bar.maxY))
        path.addLine(to: CGPoint(x: bar.minX + w * 0.28, y: bar.maxY))
        path.closeSubpath()
        let dot = w * 6 / 9
        path.addEllipse(in: CGRect(x: rect.midX - dot / 2, y: rect.maxY - dot, width: dot, height: dot))
        return path
    }
}

/// A small repeatable random source for the bursts.
private struct PieceRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
    }
}
