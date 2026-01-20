import SwiftUI

struct HabitRowChevronView: View {
    let item: HabitInstance
    let showRecurrenceLabel: Bool
    let onOpenDetail: () -> Void

    private var titleColor: Color {
        (item.completed || item.skipped) ? .gray : .white
    }

    private var isStrikethrough: Bool {
        item.completed || item.skipped
    }

    private var subtitleText: String {
        HabitRowDetailsFormatter.listSubtitleText(
            item: item,
            showRecurrenceLabel: showRecurrenceLabel
        )
    }

    var body: some View {
        if subtitleText.isEmpty {
            HabitRowCard(
                emoji: item.emoji,
                showsTrailing: true,
                emojiOpacity: item.completed ? 0.7 : 1.0,
                title: {
                    HabitRowTitle(text: item.name, color: titleColor, isStrikethrough: isStrikethrough)
                },
                subtitle: { EmptyView() },
                trailing: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            )
            .onTapGesture(perform: onOpenDetail)
        } else {
            HabitRowCard(
                emoji: item.emoji,
                showsTrailing: true,
                emojiOpacity: item.completed ? 0.7 : 1.0,
                title: {
                    HabitRowTitle(text: item.name, color: titleColor, isStrikethrough: isStrikethrough)
                },
                subtitle: {
                    HabitRowSubtitle(text: subtitleText)
                },
                trailing: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            )
            .onTapGesture(perform: onOpenDetail)
        }
    }
}
