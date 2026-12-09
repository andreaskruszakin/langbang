import SwiftUI

/// Result: "You're 92% ready to bang Japanese", a joke number the same for everyone, counting up
/// from 0 in about a second, then a pop, a thud and a hop from Bang. He says the real arithmetic
/// (one new word a round, thirty days). Under it the red curve of meeting words again draws over
/// 1.3 seconds beside a flat gray one for cramming, and its dot lands. TunnelVision's compound
/// growth chart; the curves are a sketch of the method and carry no numbers. Under Reduce Motion
/// the number shows 92 at once and the curves stand drawn.
struct ResultStep: View {
    let flow: OnboardingFlow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var count = 0
    @State private var pop: Double = 0
    @State private var red: CGFloat = 0
    @State private var dot = false

    var body: some View {
        QuestionPage(headline: OnboardingHeadline(words: words, pop: pop)) {
            VStack(spacing: 12) {
                chart
                    .onboardingRise(1)
                Text(OnboardingCopy.ResultStep.fine(flow.goal))
                    .font(.system(size: 14))
                    .foregroundStyle(LBColor.paperMuted)
                    .multilineTextAlignment(.center)
                    .onboardingRise(2)
            }
        }
        .task { await countUp() }
        .task { await draw() }
    }

    /// The headline, with the number in red. Single digits get a figure space in front, so the
    /// line doesn't rewrap while it counts.
    private var words: [HeadlineWord] {
        let shown = count < 10 ? "\u{2007}\(count)" : "\(count)"
        let title = OnboardingCopy.ResultStep.title(percent: 0)
        return title.before.split(separator: " ").map { HeadlineWord(text: String($0)) }
            + [HeadlineWord(text: "\(shown)%", accent: true)]
            + title.after.split(separator: " ").map { HeadlineWord(text: String($0)) }
    }

    /// 0 to 92 over 950 ms, easing out, then the pop.
    private func countUp() async {
        let target = OnboardingCopy.ResultStep.readiness
        guard !reduceMotion else {
            count = target
            return
        }
        let start = Date.now
        while !Task.isCancelled {
            let progress = min(1, Date.now.timeIntervalSince(start) / 0.95)
            count = Int((Double(target) * (1 - pow(1 - progress, 3))).rounded())
            if progress >= 1 { break }
            try? await Task.sleep(for: .milliseconds(16))
        }
        guard !Task.isCancelled else { return }
        OnboardHaptic.thud.play()
        flow.act(.hop)
        withAnimation(.easeOut(duration: 0.14)) { pop = 1 }
        try? await Task.sleep(for: .milliseconds(140))
        withAnimation(.spring(duration: 0.3, bounce: 0.4)) { pop = 0 }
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
        .accessibilityLabel("A sketch: words met again in bangs keep climbing over 30 days, while cramming flattens out.")
    }

    private func legend(_ text: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 14, height: 4)
            Text(text)
                .font(.system(size: 13.5))
                .foregroundStyle(LBColor.paperMuted)
        }
    }

    /// The red curve after a short wait, then the dot where it ends.
    private func draw() async {
        guard !reduceMotion else {
            red = 1
            dot = true
            return
        }
        try? await Task.sleep(for: .milliseconds(350))
        withAnimation(LBMotion.draw) { red = 1 }
        try? await Task.sleep(for: .milliseconds(1050))
        withAnimation(.spring(duration: 0.5, bounce: 0.4)) { dot = true }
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
