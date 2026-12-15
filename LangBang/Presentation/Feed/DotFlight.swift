import SwiftUI

/// The subtitle, the flight and the earned pip use the centre of the Like star.
/// Give the shader transparent sampling room without changing the dot's footprint.
struct RefractedDot: View {
    static let markerSize: CGFloat = 6
    static let markerPadding: CGFloat = 5
    let size: CGFloat
    var phase: CGFloat = 0.52

    var body: some View {
        Circle()
            .fill(.white)
            .frame(width: size, height: size)
            .padding(size * 0.6)
            .refractedMark(phase: phase, scale: size / 11)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// A pip lights when the dot from the subtitle lands. Frames are in `DotFlights.space`.
@Observable
final class DotFlights {
    struct Flight: Identifiable {
        let id = UUID()
        let from: CGPoint
        let to: CGPoint
        let start: Date
    }

    static let space = "feed"

    /// The round owns credit. The animation only tracks dots still in the air.
    private(set) var flights: [Flight] = []
    @ObservationIgnored var origins: [String: CGRect] = [:]
    /// The opening card lands on the illustration in the same coordinate space as the pips.
    var stamp: CGRect = .zero
    /// Where each pip on your card is, as the card reports it.
    @ObservationIgnored var pips: [Int: CGRect] = [:]

    func launch(clipID: String, index: Int, still: Bool) {
        guard !still, let from = origins[clipID], !from.isEmpty, let pip = pips[index] else { return }
        let inset = RefractedDot.markerPadding + RefractedDot.markerSize / 2
        let flight = Flight(from: CGPoint(x: from.maxX - inset, y: from.minY + inset),
                            to: CGPoint(x: pip.midX, y: pip.midY), start: .now)
        flights.append(flight)
        CardHapticTrace.shared.mark("dotLaunch")
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(LBFeed.dotFlight))
            guard let self, self.flights.contains(where: { $0.id == flight.id }) else { return }
            self.flights.removeAll { $0.id == flight.id }
            CardHapticTrace.shared.mark("dotLanded")
            Haptics.tap()
        }
    }

    /// A new round starts the card's pips over.
    func reset() {
        origins = [:]
        flights = []
    }
}

/// Draws the dots in the air over the whole feed, at the display's rate, only while one flies.
struct DotFlightLayer: View {
    let flights: DotFlights

    var body: some View {
        if !flights.flights.isEmpty {
            TimelineView(.animation) { context in
                ZStack {
                    ForEach(flights.flights) { flight in
                        let elapsed = context.date.timeIntervalSince(flight.start)
                        let path = Arc(from: flight.from, to: flight.to)
                        let t = progress(elapsed)
                        let lift = sin(.pi * t)
                        Canvas { canvas, _ in
                            trail(path, elapsed: elapsed, in: &canvas)
                        }
                        RefractedDot(size: 8, phase: 0.52 - 0.36 * lift)
                            .scaleEffect(0.75 + 0.25 * t + 0.8 * lift)
                            .position(path.point(t))
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func trail(_ path: Arc, elapsed: Double, in canvas: inout GraphicsContext) {
        // Two trails, each a run of short segments that fade over `dotTrail`, set off the path to
        // either side: red on the left of the direction of travel, blue on the right.
        let steps = 14
        for side in [-1.0, 1.0] {
            let colour = side < 0 ? LBColor.spillRed : LBColor.spillBlue
            for step in 0..<steps {
                let a = elapsed - LBFeed.dotTrail * Double(step + 1) / Double(steps)
                let b = elapsed - LBFeed.dotTrail * Double(step) / Double(steps)
                guard b > 0, a < LBFeed.dotFlight else { continue }
                let p = path.point(progress(max(0, a))), q = path.point(progress(min(LBFeed.dotFlight, b)))
                let normal = path.normal(progress(max(0, b)))
                let shift = CGSize(width: normal.dx * 2.5 * side, height: normal.dy * 2.5 * side)
                var segment = Path()
                segment.move(to: CGPoint(x: p.x + shift.width, y: p.y + shift.height))
                segment.addLine(to: CGPoint(x: q.x + shift.width, y: q.y + shift.height))
                let fade = 1 - Double(step) / Double(steps)
                canvas.stroke(segment, with: .color(colour.opacity(LBFeed.tint * 0.55 * fade)),
                              style: StrokeStyle(lineWidth: 3 * fade + 1, lineCap: .round))
            }
        }
    }

    /// The flight's ease, `cubic-bezier(.45, 0, .2, 1)`.
    private func progress(_ seconds: Double) -> Double {
        UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.45, y: 0), endControlPoint: UnitPoint(x: 0.2, y: 1))
            .value(at: min(1, max(0, seconds / LBFeed.dotFlight)))
    }
}

/// The dot's path: a quadratic arc that rises above both ends and leans left.
private struct Arc {
    let from: CGPoint
    let to: CGPoint

    private var control: CGPoint {
        CGPoint(x: (from.x + to.x) / 2 - 30, y: min(from.y, to.y) - 70)
    }

    func point(_ t: Double) -> CGPoint {
        let u = 1 - t
        return CGPoint(x: u * u * from.x + 2 * u * t * control.x + t * t * to.x,
                       y: u * u * from.y + 2 * u * t * control.y + t * t * to.y)
    }

    /// The unit normal at `t`, pointing left of the direction of travel.
    func normal(_ t: Double) -> CGVector {
        let dx = 2 * (1 - t) * (control.x - from.x) + 2 * t * (to.x - control.x)
        let dy = 2 * (1 - t) * (control.y - from.y) + 2 * t * (to.y - control.y)
        let length = max(0.001, hypot(dx, dy))
        return CGVector(dx: dy / length, dy: -dx / length)
    }
}
