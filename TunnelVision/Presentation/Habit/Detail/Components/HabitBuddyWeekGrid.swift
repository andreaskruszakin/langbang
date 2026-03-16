import SwiftUI

struct HabitBuddyWeekGrid: View {
    enum Style {
        case card
        case embedded
    }

    let display: HabitBuddyUpDisplay
    let accent: Color
    var style: Style = .card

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
                        HabitBuddyWeekRow(
                            row: row,
                            highlightIndex: display.highlightIndex,
                            rowHeight: rowHeight,
                            avatarSize: avatarSize,
                            accent: accent,
                            style: style,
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
                        .fill(accent.opacity(style == .embedded ? 0.04 : 0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(accent.opacity(style == .embedded ? 0.10 : 0.15), lineWidth: 1)
                        )
                        .shadow(color: accent.opacity(style == .embedded ? 0.04 : 0.08), radius: 12, x: 0, y: 0)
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

private struct HabitBuddyWeekRow: View {
    let row: HabitBuddyUpRowDisplay
    let highlightIndex: Int
    let rowHeight: CGFloat
    let avatarSize: AvatarSize
    let accent: Color
    let style: HabitBuddyWeekGrid.Style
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
                    HabitBuddyCompletionDot(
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
                    .fill(rowBackgroundFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(rowStrokeOpacity), lineWidth: 1)
            )
        }
    }

    private var rowBackgroundFill: Color {
        switch style {
        case .card:
            return row.isCurrentUser ? Color.white.opacity(0.08) : Color.white.opacity(0.05)
        case .embedded:
            return row.isCurrentUser ? Color.white.opacity(0.045) : Color.white.opacity(0.025)
        }
    }

    private var rowStrokeOpacity: Double {
        switch style {
        case .card:
            return 0.06
        case .embedded:
            return 0.035
        }
    }
}

private struct HabitBuddyCompletionDot: View {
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
