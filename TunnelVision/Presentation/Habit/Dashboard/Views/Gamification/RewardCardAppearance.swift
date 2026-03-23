import SwiftUI

/// Shared presentation styling for reward cards across reveal and collection surfaces.
extension RewardQuote.Rarity {
    var assetName: String {
        switch self {
        case .common:
            return "RewardCardCommon"
        case .rare:
            return "RewardCardRare"
        case .epic:
            return "RewardCardEpic"
        case .legendary:
            return "RewardCardLegendary"
        }
    }

    var accentColor: Color {
        switch self {
        case .common:
            return Color(red: 0.74, green: 0.76, blue: 0.78)
        case .rare:
            return Color(red: 0.25, green: 0.84, blue: 1.00)
        case .epic:
            return Color(red: 0.88, green: 0.36, blue: 1.00)
        case .legendary:
            return Color(red: 1.00, green: 0.86, blue: 0.34)
        }
    }

    var glowColor: Color {
        switch self {
        case .common:
            return .white.opacity(0.14)
        case .rare:
            return accentColor.opacity(0.24)
        case .epic:
            return accentColor.opacity(0.34)
        case .legendary:
            return accentColor.opacity(0.40)
        }
    }

    var frontOverlayGradient: LinearGradient {
        LinearGradient(
            colors: [
                .black.opacity(0.04),
                .black.opacity(0.12),
                .black.opacity(0.24)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var quoteOverlayGradient: LinearGradient {
        LinearGradient(
            colors: [
                .black.opacity(0.20),
                .black.opacity(0.32),
                .black.opacity(0.72)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var quoteBackgroundGradient: LinearGradient {
        switch self {
        case .common:
            return LinearGradient(
                colors: [
                    Color(red: 0.10, green: 0.10, blue: 0.11),
                    Color(red: 0.05, green: 0.05, blue: 0.06)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .rare:
            return LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.11, blue: 0.14),
                    Color(red: 0.03, green: 0.06, blue: 0.08)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .epic:
            return LinearGradient(
                colors: [
                    Color(red: 0.10, green: 0.05, blue: 0.14),
                    Color(red: 0.05, green: 0.02, blue: 0.08)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .legendary:
            return LinearGradient(
                colors: [
                    Color(red: 0.14, green: 0.10, blue: 0.03),
                    Color(red: 0.07, green: 0.05, blue: 0.02)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    var collectionOverlayGradient: LinearGradient {
        LinearGradient(
            colors: [
                .black.opacity(0.18),
                .black.opacity(0.30),
                .black.opacity(0.68)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var strokeColor: Color {
        accentColor.opacity(0.22)
    }
}
