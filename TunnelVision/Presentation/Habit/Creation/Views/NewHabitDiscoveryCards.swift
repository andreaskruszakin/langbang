import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Reusable cards for the habit discovery sheet.

// MARK: - Quote Card

struct HabitDiscoveryQuoteCard: View {
    let categoryTitle: String
    let emoji: String
    let title: String
    let quote: String
    let author: String?
    let imageName: String?
    let accentColor: Color
    let gradientColors: [Color]
    var showsCategoryLabel: Bool = true
    let onAdd: () -> Void

    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: 30, style: .continuous)

        VStack(alignment: .leading, spacing: 0) {
            if hasHeaderImage, let imageName {
                Image(imageName)
                    .resizable()
                    .aspectRatio(1081.0 / 554.0, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .bottom) {
                        LinearGradient(
                            colors: [Color.clear, Color.black.opacity(0.18)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 56)
                    }
            }

            VStack(alignment: .leading, spacing: 0) {
                if showsCategoryLabel {
                    HStack {
                        Text("\(emoji) \(categoryTitle)")
                            .font(.caption)
                            .bold()
                            .foregroundStyle(.white.opacity(0.7))
                            .padding(.horizontal, 12)
                            .frame(height: 30)
                            .background(CategoryPillBackground())

                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 22)
                }

                VStack(alignment: .leading, spacing: 14) {
                    inlineQuoteText
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)

                    if let author, !author.isEmpty {
                        Text("—\(author)")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.86))
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, showsCategoryLabel ? 16 : 22)
                .padding(.bottom, 22)

                Divider()
                    .overlay(Color.white.opacity(0.08))

                habitRow
            }
            .background(panelBackgroundColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if let cardUIColor {
                cardShape.fill(Color(uiColor: cardUIColor))
            } else {
                cardShape.fill(
                    LinearGradient(
                        colors: gradientColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }
        }
        .clipShape(cardShape)
        .overlay(
            cardShape
                .stroke(accentColor.opacity(0.16), lineWidth: 1)
        )
        .overlay {
            cardShape
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.06), Color.clear, Color.clear],
                        startPoint: .topLeading,
                        endPoint: .bottom
                    )
                )
                .allowsHitTesting(false)
        }
    }

    private var hasHeaderImage: Bool {
        guard let imageName else { return false }
        #if canImport(UIKit)
        return UIImage(named: imageName) != nil
        #else
        return false
        #endif
    }

    private var panelBackgroundColor: Color {
        if let cardUIColor {
            return Color(uiColor: cardUIColor)
        }
        return gradientColors.last ?? .black
    }

    private var cardUIColor: UIColor? {
        guard let imageName else { return nil }
        return HabitDiscoveryImagePalette.cardColor(named: imageName)
    }

    private var inlineQuoteText: Text {
        Text(Image(systemName: "quote.opening"))
            .font(.system(size: 24, weight: .bold))
            .foregroundStyle(.white.opacity(0.70))
        +
        Text(" ")
        +
        Text(quote)
            .font(.system(.title3, design: .serif, weight: .medium))
            .foregroundStyle(.white.opacity(0.76))
    }

    private var habitRow: some View {
        HStack(spacing: 14) {
            Text(emoji)
                .font(.title2)
                .frame(minWidth: 28, alignment: .leading)

            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 0)

            DiscoveryAddButton(accessibilityLabel: "Add \(title)") {
                onAdd()
            }
        }
        .padding(22)
        .background(habitRowBackground)
    }

    private var habitRowBackground: some View {
        Rectangle()
            .fill(Color.white.opacity(0.05))
    }
}

// MARK: - Suggestion Row

struct HabitDiscoverySuggestionRow: View {
    let title: String
    let quote: String?
    let emoji: String
    let metrics: [NewHabitDiscoveryMetric]
    let accentColor: Color
    let onAdd: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Text(emoji)
                .font(.title2)
                .frame(minWidth: 28, alignment: .leading)

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)

                if !metrics.isEmpty {
                    metricBlock
                } else if let quote, !quote.isEmpty {
                    Text(quote)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.45))
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 0)

            DiscoveryAddButton(accessibilityLabel: "Add \(title)") {
                onAdd()
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(suggestionBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
    }

    private var suggestionBackground: some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)

        return ZStack {
            shape.fill(Color.white.opacity(0.05))
            DiscoveryCardEmojiGlow(color: emojiGlowColor, cornerRadius: 26)
        }
    }

    private var emojiGlowColor: Color {
        #if canImport(UIKit)
        if let uiColor = HabitDiscoveryEmojiPalette.glowColor(for: emoji) {
            return Color(uiColor: uiColor)
        }
        #endif
        return accentColor
    }

    // MARK: - Metrics

    @ViewBuilder
    private var metricBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(metrics) { metric in
                switch metric.kind {
                case .timeRange:
                    Text(metric.text)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.52))
                case .screenTimeBlock, .healthData:
                    HStack(spacing: 8) {
                        metricBadge(for: metric.kind)

                        Text(metric.text)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.52))
                    }
                }
            }
        }
    }

    // MARK: - Metric Badges

    @ViewBuilder
    private func metricBadge(for kind: NewHabitDiscoveryMetric.Kind) -> some View {
        switch kind {
        case .screenTimeBlock:
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color(red: 0.35, green: 0.31, blue: 0.94))
                .frame(width: 18, height: 18)
                .overlay {
                    Image(systemName: "hourglass")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                }
        case .healthData:
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(.white)
                .frame(width: 18, height: 18)
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "heart.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 8, height: 7)
                        .foregroundStyle(Color(red: 1.0, green: 0.31, blue: 0.53))
                        .padding(.top, 3)
                        .padding(.trailing, 3)
                }
        case .timeRange:
            EmptyView()
        }
    }
}

// MARK: - Private Helpers

private struct DiscoveryAddButton: View {
    private enum Metrics {
        static let size: CGFloat = 46
        static let symbolFont: Font = .system(size: 18, weight: .bold)
    }

    let accessibilityLabel: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Image(systemName: "plus")
                .font(Metrics.symbolFont)
                .foregroundStyle(.white.opacity(0.92))
                .frame(width: Metrics.size, height: Metrics.size)
                .background(
                    Circle()
                        .fill(Color.white.opacity(0.08))
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

private struct CategoryPillBackground: View {
    var body: some View {
        let shape = Capsule(style: .continuous)

        if #available(iOS 26.0, *) {
            shape
                .fill(Color.white.opacity(0.04))
                .glassEffect(.regular, in: shape)
        } else {
            shape
                .fill(Color.white.opacity(0.08))
                .background(.ultraThinMaterial, in: shape)
        }
    }
}

private struct DiscoveryCardEmojiGlow: View {
    let color: Color
    let cornerRadius: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(
                RadialGradient(
                    gradient: Gradient(colors: [color.opacity(0.22), .clear]),
                    center: UnitPoint(x: 0.08, y: 0.92),
                    startRadius: 0,
                    endRadius: 120
                )
            )
            .blur(radius: 14)
            .offset(y: 4)
            .mask(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .allowsHitTesting(false)
    }
}

#if canImport(UIKit)
private enum HabitDiscoveryEmojiPalette {
    private static let cache = NSCache<NSString, UIColor>()

    static func glowColor(for emoji: String) -> UIColor? {
        let cacheKey = emoji as NSString
        if let cached = cache.object(forKey: cacheKey) {
            return cached
        }

        guard let image = renderedEmojiImage(for: emoji),
              let cgImage = image.cgImage,
              let dominant = dominantColor(for: cgImage)
        else {
            return nil
        }

        let adjustedColor = presentationGlowColor(from: dominant)
        cache.setObject(adjustedColor, forKey: cacheKey)
        return adjustedColor
    }

    private static func renderedEmojiImage(for emoji: String) -> UIImage? {
        let canvasSize = CGSize(width: 96, height: 96)
        let renderer = UIGraphicsImageRenderer(size: canvasSize)

        return renderer.image { _ in
            let text = emoji as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 72)
            ]
            let textSize = text.size(withAttributes: attributes)
            let rect = CGRect(
                x: (canvasSize.width - textSize.width) / 2,
                y: (canvasSize.height - textSize.height) / 2,
                width: textSize.width,
                height: textSize.height
            )
            text.draw(in: rect, withAttributes: attributes)
        }
    }

    private static func dominantColor(for image: CGImage) -> UIColor? {
        let width = 32
        let height = 32
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        let bitsPerComponent = 8

        var pixels = [UInt8](repeating: 0, count: width * height * bytesPerPixel)
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: bitsPerComponent,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var histogram: [UInt32: CGFloat] = [:]
        histogram.reserveCapacity(width * height)

        for index in stride(from: 0, to: pixels.count, by: bytesPerPixel) {
            let alpha = CGFloat(pixels[index + 3]) / 255
            guard alpha > 0.08 else { continue }

            let red = CGFloat(pixels[index]) / 255
            let green = CGFloat(pixels[index + 1]) / 255
            let blue = CGFloat(pixels[index + 2]) / 255

            var hue: CGFloat = 0
            var saturation: CGFloat = 0
            var brightness: CGFloat = 0
            UIColor(red: red, green: green, blue: blue, alpha: alpha)
                .getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: nil)

            guard saturation > 0.12, brightness > 0.2 else { continue }

            let hueBucket = min(Int(hue * 24), 23)
            let saturationBucket = min(Int(saturation * 6), 5)
            let brightnessBucket = min(Int(brightness * 6), 5)
            let bucket = UInt32((hueBucket << 16) | (saturationBucket << 8) | brightnessBucket)
            let weight = alpha * max(saturation, 0.35) * max(brightness, 0.35)

            histogram[bucket, default: 0] += weight
        }

        guard let dominantBucket = histogram.max(by: { $0.value < $1.value })?.key else {
            return nil
        }

        let hue = (CGFloat(Int((dominantBucket >> 16) & 0xFF)) + 0.5) / 24
        let saturation = (CGFloat(Int((dominantBucket >> 8) & 0xFF)) + 0.5) / 6
        let brightness = (CGFloat(Int(dominantBucket & 0xFF)) + 0.5) / 6

        return UIColor(hue: hue, saturation: saturation, brightness: brightness, alpha: 1)
    }

    private static func presentationGlowColor(from color: UIColor) -> UIColor {
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0

        guard color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha) else {
            return color
        }

        return UIColor(
            hue: hue,
            saturation: min(max(saturation, 0.42), 0.86),
            brightness: min(max(brightness * 0.95, 0.5), 0.82),
            alpha: alpha
        )
    }
}

private enum HabitDiscoveryImagePalette {
    private static let cache = NSCache<NSString, UIColor>()

    static func cardColor(named imageName: String) -> UIColor? {
        let cacheKey = imageName as NSString
        if let cached = cache.object(forKey: cacheKey) {
            return cached
        }

        guard let image = UIImage(named: imageName),
              let cgImage = image.cgImage,
              let dominant = dominantColor(for: cgImage)
        else {
            return nil
        }

        let adjustedColor = presentationColor(from: dominant)
        cache.setObject(adjustedColor, forKey: cacheKey)
        return adjustedColor
    }

    private static func dominantColor(for image: CGImage) -> UIColor? {
        let width = 36
        let height = 36
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        let bitsPerComponent = 8

        var pixels = [UInt8](repeating: 0, count: width * height * bytesPerPixel)
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: bitsPerComponent,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        context.interpolationQuality = .low
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var histogram: [UInt32: Int] = [:]
        histogram.reserveCapacity(width * height)

        for index in stride(from: 0, to: pixels.count, by: bytesPerPixel) {
            let alpha = Int(pixels[index + 3])
            guard alpha > 0 else { continue }

            let red = Int(pixels[index]) / 32
            let green = Int(pixels[index + 1]) / 32
            let blue = Int(pixels[index + 2]) / 32
            let bucket = UInt32((red << 16) | (green << 8) | blue)

            histogram[bucket, default: 0] += alpha
        }

        guard let dominantBucket = histogram.max(by: { $0.value < $1.value })?.key else {
            return nil
        }

        let red = CGFloat(Int((dominantBucket >> 16) & 0xFF) * 32 + 16) / 255
        let green = CGFloat(Int((dominantBucket >> 8) & 0xFF) * 32 + 16) / 255
        let blue = CGFloat(Int(dominantBucket & 0xFF) * 32 + 16) / 255

        return UIColor(red: red, green: green, blue: blue, alpha: 1)
    }

    private static func presentationColor(from color: UIColor) -> UIColor {
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0

        if color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha) {
            let adjustedSaturation = min(max(saturation * 0.92, 0.18), 0.78)
            let adjustedBrightness = min(brightness * 0.58, 0.32)
            return UIColor(
                hue: hue,
                saturation: adjustedSaturation,
                brightness: adjustedBrightness,
                alpha: alpha
            )
        }

        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        if color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
            let luminance = (0.2126 * red) + (0.7152 * green) + (0.0722 * blue)
            let targetLuminance: CGFloat = 0.26
            let factor = min(0.72, targetLuminance / max(luminance, 0.001))

            return UIColor(
                red: red * factor,
                green: green * factor,
                blue: blue * factor,
                alpha: alpha
            )
        }

        return UIColor(white: 0.14, alpha: 1)
    }
}
#endif
