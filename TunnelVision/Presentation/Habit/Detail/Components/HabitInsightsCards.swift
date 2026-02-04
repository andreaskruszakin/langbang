import SwiftUI

struct HabitInsightsSection: View {
    let display: HabitInsightsDisplay
    var isPremium: Bool = true
    var onUpgradeTap: (() -> Void)?

    var body: some View {
        let resolvedDisplay = isPremium ? display : .premiumPlaceholder
        let isLocked = !isPremium
        VStack(alignment: .leading, spacing: 16) {
            lockableCard(isLocked: isLocked) {
                BestTimeWindowCard(display: resolvedDisplay.bestTimeWindow)
            }
            lockableCard(isLocked: isLocked) {
                BestDayCard(display: resolvedDisplay.bestDay)
            }
            lockableCard(isLocked: isLocked) {
                FiveWeekCompletionCard(display: resolvedDisplay.fiveWeekCompletion)
            }
        }
    }

    @ViewBuilder
    private func lockableCard<Content: View>(
        isLocked: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        if isLocked {
            Button {
                onUpgradeTap?()
            } label: {
                content()
            }
            .buttonStyle(.plain)
        } else {
            content()
        }
    }
}

// MARK: - Best Time Window

struct BestTimeWindowCard: View {
    let display: BestTimeWindowDisplay

    var body: some View {
        InsightCardContainer(
            gradient: LinearGradient(
                colors: [
                    Color(white: 0.10),
                    Color(white: 0.08),
                    Color(white: 0.06)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text(display.title)
                    .font(.system(.footnote, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.45))

                if let windowText = display.windowText, !display.isPlaceholder {
                    Text(windowText)
                        .font(.system(.title2, weight: .bold))
                        .foregroundStyle(.white)
                }

                ZStack {
                    TimeWindowChart(
                        bars: display.bars,
                        highlightIndex: display.highlightIndex,
                        isPlaceholder: display.isPlaceholder
                    )
                    .frame(height: 96)

                    if display.isPlaceholder {
                        PlaceholderOverlay(text: display.placeholderText)
                    }
                }

                Text(display.isPlaceholder ? display.placeholderDetail : (display.summary ?? ""))
                    .font(.system(.footnote, weight: .regular))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(3)
            }
        }
    }
}

// MARK: - Best Day

struct BestDayCard: View {
    let display: BestDayDisplay

    var body: some View {
        InsightCardContainer(
            gradient: LinearGradient(
                colors: [
                    Color(white: 0.10),
                    Color(white: 0.07)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text(display.title)
                    .font(.system(.footnote, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.45))

                if let dayText = display.dayText, !display.isPlaceholder {
                    Text(dayText)
                        .font(.system(.title2, weight: .bold))
                        .foregroundStyle(.white)
                }

                ZStack {
                    DayBarChart(
                        values: display.values,
                        highlightIndex: display.highlightIndex,
                        isPlaceholder: display.isPlaceholder
                    )
                    .frame(height: 170)
                    .padding(.top, 6)
                    .padding(.bottom, 10)

                    if display.isPlaceholder {
                        PlaceholderOverlay(text: display.placeholderText)
                    }
                }

                Text(display.isPlaceholder ? display.placeholderDetail : (display.summary ?? ""))
                    .font(.system(.footnote, weight: .regular))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(3)
                    .padding(.top, 2)
            }
        }
    }
}

// MARK: - Five Week Completion

struct FiveWeekCompletionCard: View {
    let display: FiveWeekCompletionDisplay

    var body: some View {
        InsightCardContainer(
            gradient: LinearGradient(
                colors: [
                    Color(white: 0.10),
                    Color(white: 0.07),
                    Color(white: 0.05)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text(display.title)
                    .font(.system(.footnote, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.45))

                if let percentText = display.percentText, !display.isPlaceholder {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(percentText)
                            .font(.system(.title2, weight: .bold))
                            .foregroundStyle(.white)

                        Text("this week")
                            .font(.system(.footnote, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }

                ZStack {
                    FiveWeekChart(
                        values: display.values,
                        highlightIndex: display.highlightIndex,
                        isPlaceholder: display.isPlaceholder
                    )
                    .frame(height: 140)

                    if display.isPlaceholder {
                        PlaceholderOverlay(text: display.placeholderText)
                    }
                }

                Text(display.summary ?? "")
                    .font(.system(.footnote, weight: .regular))
                    .foregroundStyle(.white.opacity(display.isPlaceholder ? 0.35 : 0.55))
                    .lineLimit(3)
            }
        }
    }
}

// MARK: - Shared Containers

private struct InsightCardContainer<Content: View>: View {
    let gradient: LinearGradient
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
                .padding(20)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(gradient)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
    }
}

private struct PlaceholderOverlay: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(.callout, weight: .semibold))
            .foregroundStyle(.white.opacity(0.7))
    }
}
