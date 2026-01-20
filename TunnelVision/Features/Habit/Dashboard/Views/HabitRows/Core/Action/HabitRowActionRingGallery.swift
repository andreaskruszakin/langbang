import SwiftUI

struct HabitRowActionRingGallery: View {
    var body: some View {
        VStack(spacing: 16) {
            HabitRowActionButton(style: .complete, accessibilityLabel: "Complete") {}
            HabitRowActionButton(style: .add, accessibilityLabel: "Add") {}
            HabitRowActionButton(style: .progressAdd(0.35), accessibilityLabel: "Add progress") {}
            HabitRowActionButton(style: .progressComplete(0.7), accessibilityLabel: "Complete progress") {}
            HabitRowActionButton(style: .start, accessibilityLabel: "Start") {}
        }
        .padding()
        .background(Color.black)
        .preferredColorScheme(.dark)
    }
}

#Preview("Habit Row Action Rings") {
    HabitRowActionRingGallery()
}
