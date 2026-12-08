import SwiftUI

/// The streak flame, TunnelVision's Rive flame redrawn in code and in the icon's red. Three tongues
/// stacked from the base, each swaying on its own phase, a glow behind and a few embers rising.
///
/// - `lit` false draws a flat gray flame: the streak is waiting on today.
/// - `burning` flickers it. Only on the moment it is earned (the day banner), never at rest, so it
///   doesn't repaint every frame on a screen nobody is acting on. Reduce Motion keeps it still.
/// - Changing `lit` from false to true ignites it: it grows up out of its base with an overshoot.
struct Flame: View {
    var lit = true
    var burning = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: !burning || !lit || reduceMotion)) { context in
            let time = burning && lit && !reduceMotion ? context.date.timeIntervalSinceReferenceDate : 0
            GeometryReader { proxy in
                flame(time: time, size: proxy.size)
            }
        }
        // Ignition: the red grows up out of the gray base, TunnelVision's spring.
        .animation(.spring(response: 0.6, dampingFraction: 0.6), value: lit)
        .accessibilityHidden(true)
    }

    private func flame(time: Double, size: CGSize) -> some View {
        let outerSway = sin(time * 7.1) * 0.05 + sin(time * 12.7) * 0.025
        let midSway = sin(time * 8.3 + 1.4) * 0.06
        let coreSway = sin(time * 10.9 + 2.2) * 0.05
        let breathe = 1 + sin(time * 9.4) * 0.035
        return ZStack(alignment: .bottom) {
            if !lit {
                FlameShape(sway: 0)
                    .fill(Color.white.opacity(0.16))
                    .transition(.opacity)
            }
            if lit {
                litLayers(time: time, size: size, outerSway: outerSway, midSway: midSway, coreSway: coreSway, breathe: breathe)
                    .transition(.scale(scale: 0.25, anchor: .bottom).combined(with: .opacity))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .bottom)
    }

    private func litLayers(time: Double, size: CGSize, outerSway: Double, midSway: Double, coreSway: Double,
                           breathe: Double) -> some View {
        ZStack(alignment: .bottom) {
            Circle()
                .fill(LBColor.accent)
                .frame(width: size.width * 1.1, height: size.width * 1.1)
                .blur(radius: size.width * 0.32)
                .opacity(0.55 + (breathe - 1) * 3)
                .offset(y: size.width * 0.05)
            FlameShape(sway: outerSway)
                .fill(LinearGradient(colors: [LBColor.accentText, LBColor.accent, Color(red: 0.62, green: 0.03, blue: 0.08)],
                                     startPoint: .top, endPoint: .bottom))
                .scaleEffect(x: 1, y: breathe, anchor: .bottom)
            FlameShape(sway: midSway)
                .fill(LinearGradient(colors: [Color(red: 1, green: 0.62, blue: 0.52), LBColor.accentText],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: size.width * 0.66, height: size.height * 0.64)
                .scaleEffect(x: 1, y: 2 - breathe, anchor: .bottom)
            FlameShape(sway: coreSway)
                .fill(Color(red: 1, green: 0.9, blue: 0.86))
                .frame(width: size.width * 0.34, height: size.height * 0.34)
                .offset(y: -size.height * 0.03)
            if time > 0 { embers(time: time, size: size) }
        }
        .frame(width: size.width, height: size.height, alignment: .bottom)
    }

    /// Four sparks that rise off the tip and fade, each on its own loop.
    private func embers(time: Double, size: CGSize) -> some View {
        ZStack(alignment: .bottom) {
            ForEach(0..<4, id: \.self) { index in
                let phase = (time * 0.9 + Double(index) * 0.27).truncatingRemainder(dividingBy: 1)
                let drift = sin(time * 3 + Double(index) * 1.7) * size.width * 0.18
                Circle()
                    .fill(LBColor.accentText)
                    .frame(width: size.width * 0.07, height: size.width * 0.07)
                    .offset(x: drift + CGFloat(index - 2) * size.width * 0.08,
                            y: -size.height * (0.55 + phase * 0.65))
                    .opacity(1 - phase)
            }
        }
    }
}

/// One tongue of flame: a round base drawn up to a tip that `sway` pushes sideways, as a share of
/// the width.
private struct FlameShape: Shape {
    var sway: Double

    func path(in rect: CGRect) -> Path {
        func p(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        let s = sway, lick = sway * 0.6
        var path = Path()
        path.move(to: p(0.5, 1))
        path.addCurve(to: p(0.1, 0.66), control1: p(0.22, 1), control2: p(0.06, 0.86))
        // The left lick: up to a point, then back in to a notch.
        path.addCurve(to: p(0.22 + lick, 0.3), control1: p(0.12, 0.52), control2: p(0.18, 0.4))
        path.addCurve(to: p(0.35, 0.5), control1: p(0.27 + lick, 0.4), control2: p(0.31, 0.47))
        // The tip, curled to one side.
        path.addCurve(to: p(0.56 + s, 0), control1: p(0.36, 0.3), control2: p(0.46 + s, 0.16))
        path.addCurve(to: p(0.78, 0.42), control1: p(0.68 + s * 0.5, 0.16), control2: p(0.76, 0.3))
        // The right lick, shorter.
        path.addCurve(to: p(0.86 + lick, 0.28), control1: p(0.81, 0.37), control2: p(0.84, 0.32))
        path.addCurve(to: p(0.9, 0.66), control1: p(0.97, 0.42), control2: p(0.94, 0.54))
        path.addCurve(to: p(0.5, 1), control1: p(0.86, 0.88), control2: p(0.76, 1))
        path.closeSubpath()
        return path
    }
}
