import SwiftUI

struct HabitRowActionRingGallery: View {
    @State private var tapCount = 0
    @State private var progress: Double = 0.3

    var body: some View {
        VStack(spacing: 24) {
            // Header
            VStack(spacing: 8) {
                Text("Taps: \(tapCount)")
                    .font(.headline)
                    .foregroundStyle(.white)

                Text("Progress: \(Int(progress * 100))%")
                    .font(.subheadline)
                    .foregroundStyle(.gray)
            }

            // Progress controls
            VStack(spacing: 12) {
                Slider(value: $progress, in: 0...1)
                    .tint(.white)

                HStack(spacing: 16) {
                    Button("-25%") {
                        withAnimation { progress = max(0, progress - 0.25) }
                    }
                    .buttonStyle(.bordered)
                    .tint(.white)

                    Button("+25%") {
                        withAnimation { progress = min(1, progress + 0.25) }
                    }
                    .buttonStyle(.bordered)
                    .tint(.white)

                    Button("Reset") {
                        withAnimation { progress = 0 }
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                }
                .font(.caption.weight(.medium))
            }
            .padding(.horizontal)

            Divider()
                .background(Color.white.opacity(0.2))

            // Action buttons grid
            VStack(spacing: 16) {
                HStack(spacing: 24) {
                    VStack(spacing: 8) {
                        HabitRowActionButton(style: .complete, accessibilityLabel: "Complete") {
                            tapCount += 1
                        }
                        Text("Complete")
                            .font(.caption2)
                            .foregroundStyle(.gray)
                    }

                    VStack(spacing: 8) {
                        HabitRowActionButton(style: .add, accessibilityLabel: "Add") {
                            tapCount += 1
                        }
                        Text("Add")
                            .font(.caption2)
                            .foregroundStyle(.gray)
                    }

                    VStack(spacing: 8) {
                        HabitRowActionButton(style: .start, accessibilityLabel: "Start") {
                            tapCount += 1
                        }
                        Text("Start")
                            .font(.caption2)
                            .foregroundStyle(.gray)
                    }
                }

                HStack(spacing: 24) {
                    VStack(spacing: 8) {
                        HabitRowActionButton(style: .progressAdd(progress), accessibilityLabel: "Add progress") {
                            tapCount += 1
                            progress = min(1, progress + 0.25)
                        }
                        Text("Progress +")
                            .font(.caption2)
                            .foregroundStyle(.gray)
                    }

                    VStack(spacing: 8) {
                        HabitRowActionButton(style: .progressComplete(progress), accessibilityLabel: "Complete progress") {
                            tapCount += 1
                            progress = 1.0
                        }
                        Text("Progress ✓")
                            .font(.caption2)
                            .foregroundStyle(.gray)
                    }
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

