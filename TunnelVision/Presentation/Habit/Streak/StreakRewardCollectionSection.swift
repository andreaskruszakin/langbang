import SwiftUI

/// Displays the user's unlocked quote cards below the streak calendar.
struct StreakRewardCollectionSection: View {
    let items: [UnlockedRewardQuote]
    let isLoading: Bool

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            if isLoading && items.isEmpty {
                loadingState
            } else if items.isEmpty {
                emptyState
            } else {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(items) { item in
                        rewardCard(item)
                    }
                }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Quote Collection")
                .font(.system(.title3, weight: .bold))
                .foregroundStyle(.white)

            Text(collectionSubtitle)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.58))
        }
    }

    private var collectionSubtitle: String {
        if items.isEmpty {
            return "Unlock cards by filling the reward bar on your habits screen."
        }

        let quoteLabel = items.count == 1 ? "quote" : "quotes"
        return "\(items.count) \(quoteLabel) collected"
    }

    // MARK: - States

    private var loadingState: some View {
        HStack(spacing: 12) {
            ProgressView()
                .tint(.white.opacity(0.9))

            Text("Loading collection...")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.72))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(cardBackground)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("No cards saved yet")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white)

            Text("Complete habits and fill the reward bar to unlock your first quote card.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.58))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(cardBackground)
    }

    // MARK: - Cards

    @ViewBuilder
    private func rewardCard(_ item: UnlockedRewardQuote) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                Text(item.quote.rarity.rawValue.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(1.4)
                    .foregroundStyle(item.quote.rarity.accentColor)

                Spacer(minLength: 0)

                if let unlockedAt = item.unlockedAt {
                    Text(unlockedAt, format: .dateTime.month(.abbreviated).day())
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.42))
                }
            }

            Text(item.quote.text)
                .font(.system(.subheadline, design: .serif, weight: .semibold))
                .foregroundStyle(.white.opacity(0.94))
                .lineLimit(5)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.quote.author)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.86))

                Text("\(item.quote.field) • \(item.quote.era)")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.48))
                    .lineLimit(1)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 188, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.black)
                .overlay {
                    Image(item.quote.rarity.assetName)
                        .resizable()
                        .scaledToFill()
                        .scaleEffect(1.1)
                        .blur(radius: 16)
                        .opacity(0.26)
                }
                .overlay {
                    item.quote.rarity.collectionOverlayGradient
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(item.quote.rarity.strokeColor, lineWidth: 1)
                )
        )
        .clipShape(.rect(cornerRadius: 22))
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(Color.white.opacity(0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
    }
}

// MARK: - Preview

#Preview {
    let items = [
        UnlockedRewardQuote(
            quote: RewardQuote(
                text: "Waste no more time debating what a good person should be. Be one.",
                author: "Marcus Aurelius",
                field: "Stoicism",
                era: "121 AD",
                rarity: .epic
            ),
            unlockedAt: .now
        ),
        UnlockedRewardQuote(
            quote: RewardQuote(
                text: "The future depends on what you do today.",
                author: "Mahatma Gandhi",
                field: "Leadership",
                era: "1869",
                rarity: .common
            ),
            unlockedAt: .now.addingTimeInterval(-86400)
        )
    ]

    ScrollView {
        StreakRewardCollectionSection(items: items, isLoading: false)
            .padding(20)
    }
    .background(.black)
    .preferredColorScheme(.dark)
}
