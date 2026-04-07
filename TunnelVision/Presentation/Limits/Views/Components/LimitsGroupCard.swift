import SwiftUI

struct LimitsGroupCard<Content: View>: View {
    let title: String
    let subtitle: String?
    let showsDivider: Bool
    let onAdd: () -> Void
    let content: Content

    init(
        title: String,
        subtitle: String? = nil,
        showsDivider: Bool = false,
        onAdd: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.showsDivider = showsDivider
        self.onAdd = onAdd
        self.content = content()
    }

    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: 32, style: .continuous)

        VStack(alignment: .leading, spacing: 0) {
            header

            if showsDivider {
                Divider()
                    .overlay(Color(.separator))
                    .padding(.horizontal, 16)
            }

            VStack(alignment: .leading, spacing: 12) {
                content
            }
            .padding(.horizontal, 16)
            .padding(.top, showsDivider ? 0 : 8)
            .padding(.bottom, 24)
        }
        .background(
            cardShape
                .fill(
                    LinearGradient(
                        colors: [
                            DSColors.surfaceElevated,
                            DSColors.surfaceSecondary
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .clipShape(cardShape)
        .overlay(
            cardShape
                .stroke(Color(.separator), lineWidth: 1)
        )
        .overlay {
            cardShape
                .fill(
                    LinearGradient(
                        colors: [Color(.systemFill).opacity(0.18), Color.clear, Color.clear],
                        startPoint: .topLeading,
                        endPoint: .bottom
                    )
                )
                .allowsHitTesting(false)
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(DSTypography.title3)
                    .foregroundStyle(DSColors.textPrimary)

                if let subtitle {
                    Text(subtitle)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 16)

            LimitsCardAddButton(action: onAdd)
        }
        .padding(.horizontal, 16)
        .padding(.top, 24)
        .padding(.bottom, showsDivider ? 16 : 12)
    }
}

private struct LimitsCardAddButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Color.black.opacity(0.82))
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .fill(Color.white)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add")
    }
}

struct LimitsSuggestionRow: View {
    let systemImage: String
    let title: String
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)

                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 12)

                Image(systemName: "plus")
                    .font(.system(size: HabitRowTokens.actionSymbolSize, weight: .heavy))
                    .foregroundStyle(.primary)
                    .frame(width: HabitRowTokens.actionSize, height: HabitRowTokens.actionSize)
                    .overlay {
                        Circle()
                            .stroke(
                                Color(.separator),
                                style: StrokeStyle(lineWidth: 1, dash: [6, 4])
                            )
                    }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(
                        Color(.separator),
                        style: StrokeStyle(lineWidth: 1, dash: [8, 6])
                    )
            }
        }
        .buttonStyle(.plain)
    }
}

#Preview("Limits Group Card") {
    VStack(spacing: 16) {
        LimitsGroupCard(
            title: "Daily Limits",
            subtitle: "Set your first daily limit.",
            onAdd: {}
        ) {
            Text("Ideas to get started")
                .font(DSTypography.caption)
                .foregroundStyle(DSColors.textSecondary)

            LimitsSuggestionRow(
                systemImage: "brain",
                title: "End Brain Rot",
                subtitle: "30 min per day",
                action: {}
            )
        }

        LimitsGroupCard(
            title: "Daily Limits",
            showsDivider: true,
            onAdd: {}
        ) {
            DailyLimitRow(
                limit: DailyLimit(
                    id: UUID(),
                    appName: "Bandsintown",
                    appIconName: nil,
                    minutesPerDay: 30,
                    activeDays: Set(Weekday.allCases)
                ),
                style: .grouped
            )
        }
    }
    .padding()
    .appBackground()
    .preferredColorScheme(.dark)
}
