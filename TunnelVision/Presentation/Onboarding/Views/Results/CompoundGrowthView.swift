import SwiftUI

/// Final question-stage screen showing two diverging curves:
/// "Good Habits" curving up and "Scrolling" curving down,
/// with a Y-axis label of "FOCUS".
struct CompoundGrowthView: View {
    var onContinue: () -> Void

    @State private var curveProgress: CGFloat = 0
    @State private var didAnimate = false
    @State private var showEmojis = false
    @State private var emojiParticles: [EmojiParticle] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.top, 8)

            chart
                .aspectRatio(1, contentMode: .fit)
                .padding(.top, 28)

            Spacer(minLength: 20)

            primaryCTA
        }
        .task {
            guard !didAnimate else { return }
            didAnimate = true
            try? await Task.sleep(for: .milliseconds(400))
            withAnimation(.easeOut(duration: 1.3)) {
                curveProgress = 1
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("You can get back 1h+ per day starting now!")
                .font(.title.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)

            Text(highlightedSocialProof)
                .font(.headline.weight(.medium))
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var highlightedSocialProof: AttributedString {
        var full = AttributedString(
            "15395 people with screen time similar to yours have reduced it using Tunnelvision over the past 6 months."
        )
        full.foregroundColor = UIColor.white.withAlphaComponent(0.72)

        if let range = full.range(of: "15395 people with screen time similar to yours") {
            full[range].foregroundColor = .white
            full[range].font = .systemFont(ofSize: UIFont.preferredFont(forTextStyle: .headline).pointSize, weight: .semibold)
        }

        return full
    }

    // MARK: - Chart

    // MARK: - Chart

    private let gridCount = 5  // 5 × 5 square cells

    private var chart: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let labelSpace: CGFloat = 24  // left margin for FOCUS label
            let cellSize = (size - labelSpace) / CGFloat(gridCount)
            let gridSize = cellSize * CGFloat(gridCount)

            // Grid origin = top-left of the square grid
            let gridX = labelSpace
            let gridY = size - gridSize  // push grid to bottom

            // Axis origin = bottom-left of grid (where curves start)
            let axisLeft = gridX + cellSize   // 1 cell in from left
            let axisBottom = gridY + gridSize - cellSize  // 1 cell up from bottom
            let axisTop = gridY
            let axisRight = gridX + gridSize

            ZStack(alignment: .topLeading) {
                // Dashed outer border — exactly around the grid
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(
                        Color.white.opacity(0.16),
                        style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                    )
                    .frame(width: gridSize, height: gridSize)
                    .offset(x: gridX, y: gridY)

                // Horizontal grid lines
                ForEach(1..<gridCount, id: \.self) { i in
                    let y = gridY + cellSize * CGFloat(i)
                    Path { p in
                        p.move(to: CGPoint(x: gridX, y: y))
                        p.addLine(to: CGPoint(x: gridX + gridSize, y: y))
                    }
                    .stroke(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }

                // Vertical grid lines
                ForEach(1..<gridCount, id: \.self) { i in
                    let x = gridX + cellSize * CGFloat(i)
                    Path { p in
                        p.move(to: CGPoint(x: x, y: gridY))
                        p.addLine(to: CGPoint(x: x, y: gridY + gridSize))
                    }
                    .stroke(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }

                // Y-axis (gradient: full white at bottom → transparent at top)
                LinearGradient(
                    colors: [.white.opacity(0.0), .white],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(width: 1.6, height: axisBottom - axisTop)
                .position(x: axisLeft, y: (axisTop + axisBottom) / 2)

                // X-axis (gradient: full white at left → transparent at right)
                LinearGradient(
                    colors: [.white, .white.opacity(0.0)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: axisRight - axisLeft, height: 1.6)
                .position(x: (axisLeft + axisRight) / 2, y: axisBottom)

                // "FOCUS" label — close to the Y-axis
                Text("FOCUS")
                    .font(.system(.caption, design: .monospaced, weight: .bold))
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.7))
                    .rotationEffect(.degrees(-90))
                    .position(x: axisLeft - 14, y: (axisTop + axisBottom) / 2)

                // Good Habits starts 1 cell up, Scrolling starts 2 cells up
                let goodOrigin = CGPoint(x: axisLeft, y: axisBottom - cellSize)
                let scrollOrigin = CGPoint(x: axisLeft, y: axisBottom - cellSize * 2)

                // Good Habits — curve + rounded end
                let goodEnd = CGPoint(x: axisRight - cellSize * 0.5, y: axisTop + cellSize * 0.7)
                GoodHabitsCurveWithArrow(origin: goodOrigin, end: goodEnd)
                    .trim(from: 0, to: curveProgress)
                    .stroke(Color(red: 0.85, green: 1.0, blue: 0.85), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

                // "GOOD HABITS" label
                Text("GOOD HABITS")
                    .font(.system(.caption, design: .monospaced, weight: .bold))
                    .tracking(1.5)
                    .foregroundStyle(.white.opacity(0.9))
                    .position(x: axisRight - cellSize * 1.5, y: axisTop + cellSize * 0.55)
                    .opacity(curveProgress)

                // Scrolling — curve + rounded end
                let badEnd = CGPoint(x: axisRight - cellSize * 0.35, y: axisBottom - cellSize * 0.15)
                ScrollingCurveWithArrow(origin: scrollOrigin, end: badEnd)
                    .trim(from: 0, to: curveProgress)
                    .stroke(Color(red: 1.0, green: 0.85, blue: 0.85), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

                // "SCROLLING" label
                Text("SCROLLING")
                    .font(.system(.caption, design: .monospaced, weight: .bold))
                    .tracking(1.5)
                    .foregroundStyle(.white.opacity(0.9))
                    .position(x: axisRight - cellSize * 0.9, y: axisBottom - cellSize * 0.55)
                    .opacity(curveProgress)
            }
        }
    }

    // MARK: - CTA

    private var primaryCTA: some View {
        Group {
                if #available(iOS 26.0, *) {
                    Button(action: handleTap) {
                        Text("✋ I can do it!")
                            .font(.headline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .foregroundStyle(.black)
                    }
                    .tint(.white)
                    .buttonStyle(.glassProminent)
                } else {
                    Button(action: handleTap) {
                        Text("✋ I can do it!")
                            .font(.headline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .foregroundStyle(.black)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Color.white)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        .overlay {
            ForEach(emojiParticles) { particle in
                Text("✋")
                    .font(.system(size: particle.size))
                    .offset(x: particle.x, y: showEmojis ? particle.endY : -20)
                    .scaleEffect(showEmojis ? 0.01 : 1.0)
                    .opacity(1)
                    .animation(
                        .easeOut(duration: particle.duration).delay(particle.delay),
                        value: showEmojis
                    )
            }
            .allowsHitTesting(false)
        }
        .padding(.bottom, 24)
    }

    private func handleTap() {
        // Spawn particles in their initial visible state
        emojiParticles = (0..<8).map { _ in
            EmojiParticle(
                x: CGFloat.random(in: -140...140),
                endY: CGFloat.random(in: -350 ... -150),
                size: CGFloat.random(in: 50...90),
                endScale: CGFloat.random(in: 0.0...0.15),
                duration: Double.random(in: 0.8...1.4),
                delay: Double.random(in: 0...0.15)
            )
        }

        // Let particles render one frame at full size, then animate out
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            withAnimation {
                showEmojis = true
            }
        }

        // Continue after animation finishes
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            onContinue()
        }
    }
}

// MARK: - Curves

/// Exponential curve UP with arrowhead baked into the path so
/// trim() reveals everything together.
private struct GoodHabitsCurveWithArrow: Shape {
    let origin: CGPoint
    let end: CGPoint

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: origin)

        let dx = end.x - origin.x
        let dy = origin.y - end.y

        let cp1 = CGPoint(x: origin.x + dx * 0.50, y: origin.y - dy * 0.05)
        let cp2 = CGPoint(x: origin.x + dx * 0.82, y: origin.y - dy * 0.55)
        p.addCurve(to: end, control1: cp1, control2: cp2)
        return p
    }
}

/// Curve flattening along bottom — no arrow, rounded end.
private struct ScrollingCurveWithArrow: Shape {
    let origin: CGPoint
    let end: CGPoint

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: origin)

        let dx = end.x - origin.x
        let dy = end.y - origin.y
        // Smooth gradual descent — no sharp bend at start
        let cp1 = CGPoint(x: origin.x + dx * 0.25, y: origin.y + dy * 0.05)
        let cp2 = CGPoint(x: origin.x + dx * 0.45, y: end.y)
        p.addCurve(to: end, control1: cp1, control2: cp2)
        return p
    }
}

// MARK: - Emoji Particle

private struct EmojiParticle: Identifiable {
    let id = UUID()
    let x: CGFloat
    let endY: CGFloat
    let size: CGFloat
    let endScale: CGFloat
    let duration: Double
    let delay: Double
}

// MARK: - Previews

#Preview {
    ZStack {
        AppBackground()
        CompoundGrowthView(onContinue: {})
            .padding(.horizontal, 20)
            .padding(.top, 108)
    }
}
