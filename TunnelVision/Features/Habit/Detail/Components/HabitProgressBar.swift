import SwiftUI

struct HabitProgressBar: View {
    let progress: Double // 0…1
    let startLabel: String
    let endLabel: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Native SwiftUI Gauge replacing custom bar
            Gauge(value: progress, in: 0...1) {
                EmptyView() // No title
            } currentValueLabel: {
                EmptyView() // Hide current value label
            }
            .labelsHidden()
            .gaugeStyle(.linearCapacity)
            .tint(.white) // Use a Color for the gauge fill
            .frame(height: 16)

            // Only show labels if they're not empty
            if !startLabel.isEmpty || !endLabel.isEmpty {
                HStack {
                    Text(startLabel).foregroundStyle(.gray)
                    Spacer()
                    Text(endLabel).foregroundStyle(.gray)
                }
                .font(.footnote)
            }
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        HabitProgressBar(progress: 0.5, startLabel: "22:00", endLabel: "06:00")
            .padding()
    }
    .preferredColorScheme(.dark)
}
