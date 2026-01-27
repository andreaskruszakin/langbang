import SwiftUI

struct HabitRowChevronView: View {
    let item: HabitInstance
    let display: HabitsViewModel.HabitListRowDisplay
    let onOpenDetail: () -> Void

    var body: some View {
        if display.subtitleText.isEmpty {
            Button(action: onOpenDetail) {
                HabitRowCard(
                    emoji: item.emoji,
                    showsTrailing: true,
                    emojiOpacity: display.emojiOpacity,
                    title: {
                        HabitRowTitle(text: item.name, color: display.titleColor, isStrikethrough: display.isStrikethrough)
                    },
                    subtitle: { EmptyView() },
                    trailing: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                )
            }
            .buttonStyle(.plain)
        } else {
            Button(action: onOpenDetail) {
                HabitRowCard(
                    emoji: item.emoji,
                    showsTrailing: true,
                    emojiOpacity: display.emojiOpacity,
                    title: {
                        HabitRowTitle(text: item.name, color: display.titleColor, isStrikethrough: display.isStrikethrough)
                    },
                    subtitle: {
                        HabitRowSubtitle(text: display.subtitleText)
                    },
                    trailing: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                )
            }
            .buttonStyle(.plain)
        }
    }
}
