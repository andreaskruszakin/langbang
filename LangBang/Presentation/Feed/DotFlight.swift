import SwiftUI

/// The red dot that leaves the new word each time it is said and flies on an arc into the next empty
/// pip on your card in hand, trailing red on one side of its path and blue on the other. Frames are in
/// the feed's `DotFlights.space`. A pip lights when its dot lands, not before.
@Observable
final class DotFlights {
    struct Flight: Identifiable {
        let id = UUID()
        let from: CGPoint
        let to: CGPoint
        let start: Date
    }

    static let space = "feed"

    /// Pips lit on your card this round, and dots still in the air.
    private(set) var landed = 0
    private(set) var flights: [Flight] = []
    /// Where each pip on your card is, as the card reports it.
    @ObservationIgnored var pips: [Int: CGRect] = [:]

    /// The new word was said, at `from`. With every pip lit, or Reduce Motion on, the pip just lights.
    func launch(from: CGRect, still: Bool) {
        let index = landed + flights.count
        guard index < LBFeed.pips else { return }
        guard !still, let pip = pips[index] else {
            landed += 1
            return
        }
        let flight = Flight(from: CGPoint(x: from.midX, y: from.minY), to: CGPoint(x: pip.midX, y: pip.midY), start: .now)
        flights.append(flight)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(LBFeed.dotFlight))
            guard let self, self.flights.contains(where: { $0.id == flight.id }) else { return }
            self.flights.removeAll { $0.id == flight.id }
            self.landed += 1
            Haptics.tap()
        }
    }

    /// A new round starts the card's pips over.
    func reset() {
        landed = 0
        flights = []
    }
}

/// Draws the dots in the air over the whole feed, at the display's rate, only while one flies.
struct DotFlightLayer: View {
    let flights: DotFlights

    var body: some View {
        if !flights.flights.isEmpty {
            TimelineView(.animation) { context in
                Canvas { canvas, _ in
                    for flight in flights.flights {
                        draw(flight, at: context.date, in: &canvas)
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func draw(_ flight: DotFlights.Flight, at now: Date, in canvas: inout GraphicsContext) {
        let elapsed = now.timeIntervalSince(flight.start)
        let path = Arc(from: flight.from, to: flight.to)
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
                canvas.stroke(segment, with: .color(colour.opacity(LBFeed.tint * fade)),
                              style: StrokeStyle(lineWidth: 3 * fade + 1, lineCap: .round))
            }
        }
        guard elapsed < LBFeed.dotFlight else { return }
        let t = progress(elapsed)
        let point = path.point(t)
        // Grows as it leaves the word, shrinks into the pip.
        let size = 8 * (t < 0.5 ? 0.8 + t * 0.8 : 1.2 - (t - 0.5) * 0.8)
        canvas.fill(Path(ellipseIn: CGRect(x: point.x - size / 2, y: point.y - size / 2, width: size, height: size)),
                    with: .color(LBColor.accent))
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
