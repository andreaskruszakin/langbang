import SwiftUI

struct HabitsListSection: View {
    let items: [HabitInstance]
    let showRecurrenceLabel: Bool
    let onOpenDetail: (HabitInstance) -> Void
    let contextMenu: (HabitInstance) -> HabitContextMenu

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(items) { item in
                HabitRowChevronView(
                    item: item,
                    showRecurrenceLabel: showRecurrenceLabel,
                    onOpenDetail: { onOpenDetail(item) }
                )
                .padding(.horizontal, 16)
                .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 16, style: .continuous))
                .contextMenu { contextMenu(item) }
            }
        }
    }
}
