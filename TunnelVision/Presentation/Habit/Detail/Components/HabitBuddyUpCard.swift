import SwiftUI

struct HabitBuddyUpCard: View {
    let display: HabitBuddyUpDisplay

    private let accent = Color(red: 0.48, green: 0.95, blue: 0.40)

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

                if let headline = display.headline {
                    Text(headline)
                        .font(.system(.title2, weight: .bold))
                        .foregroundStyle(.white)
                }

                BuddyWeekGrid(display: display, accent: accent)

                Text(display.summary)
                    .font(.system(.footnote, weight: .regular))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(2)
            }
        }
    }
}

// MARK: - Week Grid

private struct BuddyWeekGrid: View {
    let display: HabitBuddyUpDisplay
    let accent: Color

    private let rowHeight: CGFloat = 44
    private let rowSpacing: CGFloat = 8
    private let avatarSize: AvatarSize = .sm
    private let gridSpacing: CGFloat = 10
    private let contentHorizontalInset: CGFloat = 6
    private let highlightHorizontalInset: CGFloat = 3
    private let highlightVerticalInset: CGFloat = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: gridSpacing) {
                Color.clear.frame(width: avatarSize.rawValue, height: 1)
                dayHeader
            }

            ZStack(alignment: .topLeading) {
                highlightColumn

                VStack(spacing: rowSpacing) {
                    ForEach(display.rows) { row in
                        BuddyWeekRow(
                            row: row,
                            highlightIndex: display.highlightIndex,
                            rowHeight: rowHeight,
                            avatarSize: avatarSize,
                            accent: accent,
                            gridSpacing: gridSpacing,
                            contentHorizontalInset: contentHorizontalInset
                        )
                    }
                }
            }
            .frame(height: rowsHeight)
        }
    }

    private var dayHeader: some View {
        HStack(spacing: 0) {
            ForEach(display.weekdaySymbols.indices, id: \.self) { index in
                Text(display.weekdaySymbols[index])
                    .font(.system(.caption2, weight: .bold))
                    .foregroundStyle(index == display.highlightIndex ? .white : .white.opacity(0.35))
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, contentHorizontalInset)
    }

    private var highlightColumn: some View {
        HStack(spacing: gridSpacing) {
            Color.clear
                .frame(width: avatarSize.rawValue, height: 1)

            HStack(spacing: 0) {
                ForEach(display.weekdaySymbols.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(accent.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(accent.opacity(0.15), lineWidth: 1)
                        )
                        .shadow(color: accent.opacity(0.08), radius: 12, x: 0, y: 0)
                        .padding(.horizontal, highlightHorizontalInset)
                        .opacity(index == display.highlightIndex ? 1 : 0)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, contentHorizontalInset)
            .frame(height: rowsHeight + (highlightVerticalInset * 2))
            .offset(y: -highlightVerticalInset)
        }
        .allowsHitTesting(false)
    }

    private var rowsHeight: CGFloat {
        (rowHeight * CGFloat(display.rows.count))
            + (rowSpacing * CGFloat(max(0, display.rows.count - 1)))
    }
}

// MARK: - Row

private struct BuddyWeekRow: View {
    let row: HabitBuddyUpRowDisplay
    let highlightIndex: Int
    let rowHeight: CGFloat
    let avatarSize: AvatarSize
    let accent: Color
    let gridSpacing: CGFloat
    let contentHorizontalInset: CGFloat

    var body: some View {
        HStack(spacing: gridSpacing) {
            AvatarView(
                url: row.avatarURL?.absoluteString,
                size: avatarSize,
                accessibilityLabel: row.name
            )

            HStack(spacing: 0) {
                ForEach(row.dayStates.indices, id: \.self) { index in
                    BuddyCompletionDot(
                        state: row.dayStates[index],
                        isHighlightedDay: index == highlightIndex,
                        accent: accent
                    )
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, contentHorizontalInset)
            .frame(height: rowHeight)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(row.isCurrentUser ? Color.white.opacity(0.08) : Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
            )
        }
    }
}

// MARK: - Dot

private struct BuddyCompletionDot: View {
    let state: HabitBuddyDayState
    let isHighlightedDay: Bool
    let accent: Color

    var body: some View {
        let size: CGFloat = isHighlightedDay ? 18 : 14

        ZStack {
            Circle()
                .fill(fillColor)
                .frame(width: size, height: size)
                .overlay(
                    Circle()
                        .strokeBorder(strokeColor, lineWidth: isHighlightedDay ? 2.5 : 2)
                )
                .shadow(
                    color: glowColor,
                    radius: isHighlightedDay && state == .completed ? 8 : 0,
                    x: 0,
                    y: 0
                )

            if state == .completed {
                Image(systemName: "checkmark")
                    .font(.system(size: isHighlightedDay ? 9 : 7, weight: .bold))
                    .foregroundStyle(.black)
            }
        }
    }

    private var fillColor: Color {
        switch state {
        case .completed: return .white
        case .pending, .empty: return .clear
        }
    }

    private var strokeColor: Color {
        switch state {
        case .completed: return .white
        case .pending: return Color.white.opacity(isHighlightedDay ? 0.6 : 0.45)
        case .empty: return Color.white.opacity(isHighlightedDay ? 0.2 : 0.12)
        }
    }

    private var glowColor: Color {
        state == .completed ? Color.white.opacity(0.25) : .clear
    }
}

// MARK: - Preview

#Preview("Buddy Up Card") {
    let display = HabitBuddyUpDisplay(
        title: "Buddy up",
        headline: "3/14 this week",
        weekdaySymbols: ["M", "T", "W", "T", "F", "S", "S"],
        highlightIndex: 4,
        rows: [
            HabitBuddyUpRowDisplay(
                id: UUID(),
                name: "You",
                avatarText: "🔥",
                avatarURL: nil,
                isCurrentUser: true,
                dayStates: [.completed, .empty, .completed, .empty, .completed, .empty, .empty]
            ),
            HabitBuddyUpRowDisplay(
                id: UUID(),
                name: "Olim",
                avatarText: "O",
                avatarURL: nil,
                isCurrentUser: false,
                dayStates: [.empty, .empty, .empty, .empty, .pending, .empty, .empty]
            )
        ],
        summary: "Complete today to keep your shared streak moving."
    )

    ZStack {
        Color.black.ignoresSafeArea()
        HabitBuddyUpCard(display: display)
            .padding(16)
    }
    .preferredColorScheme(.dark)
    .environment(AvatarStore())
    .environment(ImageCache())
}
