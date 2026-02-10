import SwiftUI

// MARK: - Charts

struct TimeWindowChart: View {
    let bars: [CGFloat]
    let highlightIndex: Int?
    let isPlaceholder: Bool

    var body: some View {
        GeometryReader { geo in
            let maxHeight = geo.size.height
            let baselineY = maxHeight * 0.72
            let barMaxHeight = baselineY - 8
            let barWidth: CGFloat = 7
            let stepX = geo.size.width / CGFloat(max(bars.count - 1, 1))

            ZStack(alignment: .bottomLeading) {
                baselinePath(
                    width: geo.size.width,
                    baselineY: baselineY,
                    barWidth: barWidth,
                    stepX: stepX,
                    barMaxHeight: barMaxHeight
                )
                .stroke(style: StrokeStyle(lineWidth: 1, dash: [6, 6]))
                .foregroundStyle(Color.white.opacity(0.5))

                ForEach(bars.indices, id: \.self) { index in
                    let value = bars[index]
                    let height = value < 0.06 ? 0 : max(6, value * barMaxHeight)
                    if height > 0 {
                        Capsule()
                            .fill(barColor(for: index))
                            .frame(width: barWidth, height: height)
                            .position(x: CGFloat(index) * stepX, y: baselineY - height / 2)
                    }
                }
            }
            .opacity(isPlaceholder ? 0.35 : 1)
        }
    }

    private func barColor(for index: Int) -> Color {
        if let highlightIndex, highlightIndex == index {
            return Color.white
        }
        return Color.white.opacity(0.9)
    }

    private func baselinePath(
        width: CGFloat,
        baselineY: CGFloat,
        barWidth: CGFloat,
        stepX: CGFloat,
        barMaxHeight: CGFloat
    ) -> Path {
        var cutRanges: [(CGFloat, CGFloat)] = []

        for index in bars.indices {
            let value = bars[index]
            let height = value < 0.06 ? 0 : max(6, value * barMaxHeight)
            guard height > 0 else { continue }
            let x = CGFloat(index) * stepX
            let start = max(0, x - barWidth / 2 - 6)
            let end = min(width, x + barWidth / 2 + 6)
            cutRanges.append((start, end))
        }

        cutRanges.sort { $0.0 < $1.0 }
        var merged: [(CGFloat, CGFloat)] = []
        for range in cutRanges {
            if let last = merged.last, range.0 <= last.1 {
                merged[merged.count - 1] = (last.0, max(last.1, range.1))
            } else {
                merged.append(range)
            }
        }

        var path = Path()
        var cursor: CGFloat = 0
        for range in merged {
            if range.0 > cursor {
                path.move(to: CGPoint(x: cursor, y: baselineY))
                path.addLine(to: CGPoint(x: range.0, y: baselineY))
            }
            cursor = max(cursor, range.1)
        }
        if cursor < width {
            path.move(to: CGPoint(x: cursor, y: baselineY))
            path.addLine(to: CGPoint(x: width, y: baselineY))
        }
        return path
    }
}

struct DayBarChart: View {
    let values: [Int]
    let highlightIndex: Int?
    let isPlaceholder: Bool

    private let labels = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    var body: some View {
        let maxValue = max(values.max() ?? 1, 1)
        HStack(alignment: .bottom, spacing: 10) {
            ForEach(values.indices, id: \.self) { index in
                VStack(spacing: 12) {
                    Text("\(values[index])")
                        .font(.system(.caption2, weight: .semibold))
                        .foregroundStyle(numberColor(for: index))

                    ZStack(alignment: .bottom) {
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.10),
                                        Color.white.opacity(0.04)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: 140)
                            .shadow(color: Color.black.opacity(0.35), radius: 16, x: 0, y: 12)

                        Capsule()
                            .fill(barColor(for: index))
                            .frame(height: barHeight(value: values[index], maxValue: maxValue))
                            .shadow(color: barShadowColor(for: index), radius: 14, x: 0, y: 8)
                    }

                    Text(labels[index])
                        .font(.system(.caption, weight: .semibold))
                        .foregroundStyle(labelColor(for: index))
                }
            }
        }
        .opacity(isPlaceholder ? 0.4 : 1)
    }

    private func barHeight(value: Int, maxValue: Int) -> CGFloat {
        let minHeight: CGFloat = 24
        let maxHeight: CGFloat = 140
        let ratio = CGFloat(value) / CGFloat(maxValue)
        return minHeight + (maxHeight - minHeight) * ratio
    }

    private func barColor(for index: Int) -> AnyShapeStyle {
        if let highlightIndex, highlightIndex == index {
            return AnyShapeStyle(
                LinearGradient(
                    colors: [
                        Color(red: 0.64, green: 0.83, blue: 1.0),
                        Color(red: 0.52, green: 0.74, blue: 0.96)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
        return AnyShapeStyle(
            LinearGradient(
                colors: [
                    Color(red: 0.46, green: 0.56, blue: 0.66).opacity(0.7),
                    Color(red: 0.38, green: 0.48, blue: 0.58).opacity(0.6)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private func barShadowColor(for index: Int) -> Color {
        if let highlightIndex, highlightIndex == index {
            return Color(red: 0.50, green: 0.78, blue: 1.0).opacity(0.45)
        }
        return Color.black.opacity(0.35)
    }

    private func numberColor(for index: Int) -> Color {
        if let highlightIndex, highlightIndex == index {
            return .white
        }
        return Color.white.opacity(0.4)
    }

    private func labelColor(for index: Int) -> Color {
        if let highlightIndex, highlightIndex == index {
            return .white
        }
        return Color.white.opacity(0.45)
    }
}

struct FiveWeekChart: View {
    let values: [Double]
    let highlightIndex: Int?
    let isPlaceholder: Bool

    private let labels = ["Week 1", "Week 2", "Week 3", "Week 4", "Week 5"]
    private let accentColor = Color(red: 0.48, green: 0.95, blue: 0.40)

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height - 24
            let stepX = width / CGFloat(max(values.count - 1, 1))

            ZStack(alignment: .topLeading) {
                VStack(spacing: height / 3) {
                    ForEach(0..<3, id: \.self) { _ in
                        Rectangle()
                            .fill(Color.white.opacity(0.08))
                            .frame(height: 1)
                    }
                }
                .padding(.top, 8)

                Path { path in
                    for index in values.indices {
                        let x = CGFloat(index) * stepX
                        let y = height - (height * CGFloat(values[index]))
                        if index == values.startIndex {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(accentColor, lineWidth: 2)
                .opacity(isPlaceholder ? 0.35 : 1)

                ForEach(values.indices, id: \.self) { index in
                    let x = CGFloat(index) * stepX
                    let pointX = clampedPointX(x, width: width)
                    let y = height - (height * CGFloat(values[index]))
                    let isHighlight = highlightIndex == index
                    Circle()
                        .fill(isHighlight ? accentColor : Color(red: 0.06, green: 0.14, blue: 0.10))
                        .frame(width: isHighlight ? 12 : 10, height: isHighlight ? 12 : 10)
                        .overlay(
                            Circle()
                                .strokeBorder(accentColor, lineWidth: isHighlight ? 3 : 2)
                        )
                        .shadow(color: isHighlight ? accentColor.opacity(0.35) : .clear, radius: 6, x: 0, y: 2)
                        .position(x: pointX, y: y)
                        .opacity(isPlaceholder ? 0.35 : 1)

                    percentageBadge(
                        value: values[index],
                        isHighlight: isHighlight,
                        position: CGPoint(x: pointX, y: labelY(pointY: y, height: height))
                    )
                }
            }
        }
        .overlay(alignment: .bottom) {
            HStack(spacing: 0) {
                ForEach(labels.indices, id: \.self) { index in
                    Text(labels[index])
                        .font(.system(.caption2, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(labelColor(for: index))
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 12)
        }
        .opacity(isPlaceholder ? 0.4 : 1)
    }

    private func labelColor(for index: Int) -> Color {
        if let highlightIndex, highlightIndex == index {
            return .white
        }
        return Color.white.opacity(0.45)
    }

    private func percentageBadge(value: Double, isHighlight: Bool, position: CGPoint) -> some View {
        let clamped = max(0, min(1, value))
        let percent = Int(round(clamped * 100))
        return Text("\(percent)%")
            .font(.system(.caption2, weight: .semibold))
            .foregroundStyle(isHighlight ? .black : .white.opacity(0.9))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isHighlight ? accentColor : Color.white.opacity(0.16))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.white.opacity(isHighlight ? 0.0 : 0.08), lineWidth: 1)
            )
            .position(position)
    }

    private func labelY(pointY: CGFloat, height: CGFloat) -> CGFloat {
        let below = pointY + 18
        let above = pointY - 18
        let minY: CGFloat = 16
        let maxY: CGFloat = height - 16

        if below > maxY {
            return max(minY, above)
        }
        if below < minY {
            return min(maxY, pointY + 24)
        }
        return below
    }

    private func clampedPointX(_ x: CGFloat, width: CGFloat) -> CGFloat {
        let inset: CGFloat = 24
        return min(max(inset, x), max(inset, width - inset))
    }
}
