import SwiftUI

/// Result: the Daily answer as arithmetic (one new word a round, thirty days), and two curves that
/// draw themselves, cramming in gray first and then meeting words again in red, with a dot landing
/// at the red one's end. TunnelVision's compound growth chart. The curves are a sketch of the method
/// and carry no numbers.
struct ResultStep: View {
    let goal: DailyGoal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var gray: CGFloat = 0
    @State private var red: CGFloat = 0
    @State private var dot = false

    var body: some View {
        OnboardingPage(title: OnboardingCopy.ResultStep.title(goal), subtitle: OnboardingCopy.ResultStep.subtitle) {
            VStack(spacing: 12) {
                chart
                Text(OnboardingCopy.ResultStep.fine(goal))
                    .font(.system(size: 14))
                    .foregroundStyle(LBColor.paperMuted)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 8)
        }
        .task { await draw() }
    }

    private var chart: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                let size = proxy.size
                ZStack(alignment: .topLeading) {
                    ForEach([38.0, 76, 114, 152], id: \.self) { y in
                        Path { path in
                            path.move(to: Curve.point(0, y, in: size))
                            path.addLine(to: Curve.point(Curve.box.width, y, in: size))
                        }
                        .stroke(LBColor.paperEdge, style: StrokeStyle(lineWidth: 1, dash: [3, 5]))
                    }
                    Curve(kind: .cramming)
                        .trim(from: 0, to: gray)
                        .stroke(LBColor.paperMuted.opacity(0.45), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    Curve(kind: .spaced)
                        .trim(from: 0, to: red)
                        .stroke(LBColor.accent, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                    Circle()
                        .fill(LBColor.accent)
                        .frame(width: 13, height: 13)
                        .scaleEffect(dot ? 1 : 0.2)
                        .opacity(dot ? 1 : 0)
                        .position(Curve.point(314, 14, in: size))
                    Text(OnboardingCopy.ResultStep.axis)
                        .font(.system(size: 12))
                        .foregroundStyle(LBColor.paperMuted)
                    Text(OnboardingCopy.ResultStep.span)
                        .font(.system(size: 12))
                        .foregroundStyle(LBColor.paperMuted)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                }
            }
            .aspectRatio(Curve.box.width / Curve.box.height, contentMode: .fit)
            HStack(spacing: 16) {
                legend(OnboardingCopy.ResultStep.spaced, color: LBColor.accent)
                legend(OnboardingCopy.ResultStep.cramming, color: LBColor.paperMuted.opacity(0.45))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 14)
        .background(LBColor.paperCard, in: RoundedRectangle(cornerRadius: LBOnboard.cardCorner, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A sketch: words met again in clips keep climbing over 30 days, while cramming flattens out.")
    }

    private func legend(_ text: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 14, height: 4)
            Text(text)
                .font(.system(size: 13.5))
                .foregroundStyle(LBColor.paperMuted)
        }
    }

    /// Gray, then red, then the dot. On an ease-out the last fifth of each draw barely moves, so
    /// the next piece starts there rather than waiting out the full 1.3 seconds.
    private func draw() async {
        guard !reduceMotion else {
            gray = 1; red = 1; dot = true
            return
        }
        withAnimation(LBMotion.draw) { gray = 1 }
        try? await Task.sleep(for: .milliseconds(1000))
        withAnimation(LBMotion.draw) { red = 1 }
        try? await Task.sleep(for: .milliseconds(1100))
        withAnimation(LBMotion.pop) { dot = true }
    }
}

/// The two curves, drawn in the mock's 318 by 190 box and scaled to whatever box they get.
private struct Curve: Shape {
    enum Kind { case cramming, spaced }
    let kind: Kind

    static let box = CGSize(width: 318, height: 190)

    static func point(_ x: CGFloat, _ y: CGFloat, in size: CGSize) -> CGPoint {
        CGPoint(x: x * size.width / box.width, y: y * size.height / box.height)
    }

    func path(in rect: CGRect) -> Path {
        let p = { (x: CGFloat, y: CGFloat) in Self.point(x, y, in: rect.size) }
        var path = Path()
        path.move(to: p(4, 172))
        switch kind {
        case .cramming:
            path.addCurve(to: p(190, 156), control1: p(70, 168), control2: p(130, 160))
            path.addCurve(to: p(314, 151), control1: p(250, 152), control2: p(280, 152))
        case .spaced:
            path.addCurve(to: p(200, 92), control1: p(80, 166), control2: p(140, 138))
            path.addCurve(to: p(314, 14), control1: p(260, 46), control2: p(286, 26))
        }
        return path
    }
}
