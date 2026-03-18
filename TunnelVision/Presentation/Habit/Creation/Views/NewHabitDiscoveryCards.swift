import SwiftUI

// Reusable cards for the habit discovery sheet.

// MARK: - Quote Card

struct HabitDiscoveryQuoteCard: View {
    let categoryTitle: String
    let emoji: String
    let title: String
    let quote: String
    let author: String?
    let accentColor: Color
    let gradientColors: [Color]
    var showsCategoryLabel: Bool = true
    let onAdd: () -> Void

    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: 30, style: .continuous)

        VStack(alignment: .leading, spacing: 20) {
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
            }

            // Editorial content block: quote first, then attribution.
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: "quote.opening")
                    .font(.title2)
                    .bold()
                    .foregroundStyle(accentColor)

                Text(quote)
                    .font(.system(.headline, design: .serif, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)

                if let author, !author.isEmpty {
                    Text("— \(author)")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white.opacity(0.82))
                }
            }

            Divider()
                .overlay(Color.white.opacity(0.08))

            // Action row: icon, habit title, add button.
            HStack(spacing: 14) {
                Text(emoji)
                    .font(.title2)
                    .frame(minWidth: 28, alignment: .leading)

                Text(title)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 0)

                DiscoveryAddButton(accessibilityLabel: "Add \(title)") {
                    onAdd()
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            cardShape
                .fill(
                    LinearGradient(
                        colors: gradientColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .clipShape(cardShape)
        .overlay(
            cardShape
                .stroke(accentColor.opacity(0.16), lineWidth: 1)
        )
        .overlay {
            cardShape
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.10), Color.clear, Color.clear],
                        startPoint: .topLeading,
                        endPoint: .bottom
                    )
                )
                .allowsHitTesting(false)
        }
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
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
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
