import SwiftUI

struct HabitRowActionRingGallery: View {
    @State private var tapCount = 0

    var body: some View {
        VStack(spacing: 20) {
            Text("Taps: \(tapCount)")
                .font(.headline)
                .foregroundStyle(.white)

            VStack(spacing: 16) {
                HabitRowActionButton(style: .complete, accessibilityLabel: "Complete") {
                    tapCount += 1
                }
                HabitRowActionButton(style: .add, accessibilityLabel: "Add") {
                    tapCount += 1
                }
                HabitRowActionButton(style: .progressAdd(0.35), accessibilityLabel: "Add progress") {
                    tapCount += 1
                }
                HabitRowActionButton(style: .progressComplete(0.7), accessibilityLabel: "Complete progress") {
                    tapCount += 1
                }
                HabitRowActionButton(style: .start, accessibilityLabel: "Start") {
                    tapCount += 1
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .preferredColorScheme(.dark)
    }
}

#Preview("Habit Row Action Rings", traits: .sizeThatFitsLayout) {
    HabitRowActionRingGallery()
}
