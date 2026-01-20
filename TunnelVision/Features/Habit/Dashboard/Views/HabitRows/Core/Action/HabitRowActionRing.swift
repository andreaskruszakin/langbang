import SwiftUI

enum HabitRowActionRingBaseStyle {
    case dashed
    case solid
    case hidden
}

struct HabitRowActionRing<Content: View>: View {

    let size: CGFloat
    let baseRingStyle: HabitRowActionRingBaseStyle
    let progress: Double?
    let backgroundColor: Color
    let baseRingColor: Color
    let progressRingColor: Color
    let lineWidth: CGFloat
    let dashPattern: [CGFloat]
    let useNativeProgressRing: Bool
    let progressRingScale: CGFloat
    let content: Content

    init(
        size: CGFloat,
        baseRingStyle: HabitRowActionRingBaseStyle,
        progress: Double? = nil,
        backgroundColor: Color = .clear,
        baseRingColor: Color = Color(red: 120 / 255, green: 120 / 255, blue: 128 / 255, opacity: 0.16),
        progressRingColor: Color = Color.white,
        lineWidth: CGFloat = 3,
        dashPattern: [CGFloat] = [6, 6],
        useNativeProgressRing: Bool = true,
        progressRingScale: CGFloat = 0.7,
        @ViewBuilder content: () -> Content
    ) {
        self.size = size
        self.baseRingStyle = baseRingStyle
        self.progress = progress
        self.backgroundColor = backgroundColor
        self.baseRingColor = baseRingColor
        self.progressRingColor = progressRingColor
        self.lineWidth = lineWidth
        self.dashPattern = dashPattern
        self.useNativeProgressRing = useNativeProgressRing
        self.progressRingScale = progressRingScale
        self.content = content()
    }

    var body: some View {
        let usesNativeGauge = useNativeProgressRing && progress != nil
        ZStack {
            Circle()
                .fill(backgroundColor)

            if !usesNativeGauge {
                baseRing
            }

            if let progress, progress > 0 {
                if useNativeProgressRing {
                    if #available(iOS 16.0, *) {
                        Gauge(value: min(1, max(0, progress))) {
                            EmptyView()
                        }
                        .gaugeStyle(.accessoryCircularCapacity)
                        .tint(progressRingColor)
                        .frame(width: size, height: size)
                        .scaleEffect(progressRingScale)
                    } else {
                        Circle()
                            .trim(from: 0, to: min(1, max(0, progress)))
                            .stroke(
                                progressRingColor,
                                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                    }
                } else {
                    Circle()
                        .trim(from: 0, to: min(1, max(0, progress)))
                        .stroke(
                            progressRingColor,
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                }
            }

            content
        }
        .frame(width: size, height: size)
    }

    @ViewBuilder
    private var baseRing: some View {
        switch baseRingStyle {
        case .dashed:
            Circle()
                .stroke(
                    baseRingColor,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, dash: dashPattern)
                )
        case .solid:
            Circle()
                .stroke(baseRingColor, lineWidth: lineWidth)
        case .hidden:
            EmptyView()
        }
    }
}
