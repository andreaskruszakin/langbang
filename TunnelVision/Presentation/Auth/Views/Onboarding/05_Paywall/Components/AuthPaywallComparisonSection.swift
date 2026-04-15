import SwiftUI

// MARK: - Models

private struct PaywallComparisonRow: Identifiable {
    let id = UUID()
    let title: String
    let includedInFree: Bool
    let includedInPlus: Bool
}

// MARK: - Comparison Section

struct AuthPaywallComparisonSection: View {
    private let accent = Color(red: 0.75, green: 0.94, blue: 1.0)
    private let accentGradient = LinearGradient(
        stops: [
            .init(color: Color(red: 0.42, green: 0.86, blue: 1.0), location: 0.0),
            .init(color: Color(red: 0.75, green: 0.94, blue: 1.0), location: 1.0)
        ],
        startPoint: .leading,
        endPoint: .trailing
    )

    private let rows: [PaywallComparisonRow] = [
        .init(title: "Track habits & streaks", includedInFree: true, includedInPlus: true),
        .init(title: "Leaderboard & friends", includedInFree: true, includedInPlus: true),
        .init(title: "Friend-approved unlocks", includedInFree: true, includedInPlus: true),
        .init(title: "Unlimited habits", includedInFree: false, includedInPlus: true),
        .init(title: "Unlimited Visions", includedInFree: false, includedInPlus: true),
        .init(title: "Daily app limits", includedInFree: false, includedInPlus: true),
        .init(title: "Focus schedules", includedInFree: false, includedInPlus: true),
        .init(title: "Habit analytics", includedInFree: false, includedInPlus: true),
        .init(title: "AI reflections", includedInFree: false, includedInPlus: true),
        .init(title: "Widgets", includedInFree: false, includedInPlus: true)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Make real change happen")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.75))

            (
                Text("Put ").foregroundStyle(.white)
                + Text("all the chances on your side ").foregroundStyle(accentGradient)
                + Text("with Plus").foregroundStyle(.white)
            )
            .font(.title.weight(.bold))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 8)

            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Spacer().frame(maxWidth: .infinity)

                    VStack(spacing: 6) {
                        Text("😌")
                            .font(.system(size: 28))
                        Text("Free")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 96)

                    VStack(spacing: 6) {
                        Text("⚡️")
                            .font(.system(size: 28))
                        Text("Plus")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(accent)
                    }
                    .frame(width: 110)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 18)

                Divider().overlay(Color.white.opacity(0.1))

                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    comparisonRow(row, isLast: index == rows.count - 1)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )
        }
    }

    private func comparisonRow(_ row: PaywallComparisonRow, isLast: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text(row.title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)

                comparisonMark(isEnabled: row.includedInFree, color: .white.opacity(0.35))
                    .frame(width: 96)

                comparisonMark(isEnabled: row.includedInPlus, color: accent)
                    .frame(width: 110)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 18)

            if !isLast {
                Divider().overlay(Color.white.opacity(0.1))
            }
        }
    }

    @ViewBuilder
    private func comparisonMark(isEnabled: Bool, color: Color) -> some View {
        if isEnabled {
            Image(systemName: "checkmark")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(color)
        } else {
            Color.clear.frame(width: 1, height: 1)
        }
    }
}
