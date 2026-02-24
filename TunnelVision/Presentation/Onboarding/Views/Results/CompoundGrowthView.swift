import SwiftUI

/// Final question-stage screen that introduces the personalized focus plan.
struct CompoundGrowthView: View {
    var onContinue: () -> Void

    @State private var curveProgress: CGFloat = 0
    @State private var didAnimate = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.top, 8)

            chart
                .frame(height: 380)
                .padding(.top, 28)

            Spacer(minLength: 20)

            primaryCTA
        }
        .task {
            guard !didAnimate else { return }
            didAnimate = true
            withAnimation(.easeOut(duration: 1.15)) {
                curveProgress = 1
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Your plan is ready")
                .font(.title.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)

            Text("Based on your answers, we built a 2-week path to reduce distractions and build momentum.")
                .font(.title3.weight(.medium))
                .foregroundStyle(.gray)
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var chart: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height

            let leftX = width * 0.12
            let rightX = width * 0.88
            let axisBottomY = height * 0.82
            let startY = height * 0.66
            let endY = height * 0.20

            ZStack(alignment: .topLeading) {
                ForEach(0..<5, id: \.self) { index in
                    let y = axisBottomY - (CGFloat(index) * (height * 0.13))
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: width, y: y))
                    }
                    .stroke(Color.white.opacity(0.16), lineWidth: 1)
                }

                Path { path in
                    path.move(to: CGPoint(x: leftX, y: axisBottomY))
                    path.addLine(to: CGPoint(x: leftX, y: startY))
                }
                .stroke(Color.white.opacity(0.42), style: StrokeStyle(lineWidth: 1.4, dash: [5, 4]))

                Path { path in
                    path.move(to: CGPoint(x: rightX, y: axisBottomY))
                    path.addLine(to: CGPoint(x: rightX, y: endY))
                }
                .stroke(Color.white.opacity(0.55), style: StrokeStyle(lineWidth: 1.6, dash: [5, 4]))

                PlanGrowthCurve(start: CGPoint(x: leftX, y: startY), end: CGPoint(x: rightX, y: endY))
                    .trim(from: 0, to: curveProgress)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.78),
                                Color.white
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round)
                    )

                Circle()
                    .fill(Color.white.opacity(0.92))
                    .frame(width: 14, height: 14)
                    .position(x: leftX, y: startY)

                Circle()
                    .fill(Color.white.opacity(curveProgress))
                    .frame(width: 14, height: 14)
                    .position(x: rightX, y: endY)

                statusTag("Distracted", at: CGPoint(x: leftX + 6, y: startY - 42))
                statusTag("In Flow", at: CGPoint(x: rightX - 4, y: endY - 42))
                    .opacity(curveProgress)

                Text("Now")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .position(x: leftX, y: axisBottomY + 36)

                Text("In 2 weeks")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .position(x: rightX, y: axisBottomY + 36)
            }
        }
    }

    private func statusTag(_ text: String, at point: CGPoint) -> some View {
        Text(text)
            .font(.headline.weight(.semibold))
            .foregroundStyle(.black.opacity(0.86))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.96))
            )
            .position(point)
    }

    private var primaryCTA: some View {
        Group {
            if #available(iOS 26.0, *) {
                Button(action: onContinue) {
                    Text("Get Started")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .foregroundStyle(.black)
                }
                .tint(.white)
                .buttonStyle(.glassProminent)
            } else {
                Button(action: onContinue) {
                    Text("Get Started")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .foregroundStyle(.black)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.white)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.bottom, 24)
    }
}

private struct PlanGrowthCurve: Shape {
    let start: CGPoint
    let end: CGPoint

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: start)

        let width = end.x - start.x
        let cp1 = CGPoint(x: start.x + width * 0.56, y: start.y)
        let cp2 = CGPoint(x: end.x, y: start.y - (start.y - end.y) * 0.2)

        path.addCurve(to: end, control1: cp1, control2: cp2)
        return path
    }
}

#Preview {
    ZStack {
        AppBackground()
        CompoundGrowthView(onContinue: {})
            .padding(.horizontal, 20)
            .padding(.top, 108)
    }
}
