import SwiftUI

/// Shared context menu for habit rows.
struct HabitContextMenu: View {
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Group {
            Button(action: onEdit) {
                Label("Edit", systemImage: "pencil")
            }
            Button(role: .destructive, action: onDelete) {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}
