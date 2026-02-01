import SwiftUI

struct TimerDurationPickerSheet: View {
    @Binding var seconds: Int?
    @State private var hours: Int = 0
    @State private var minutes: Int = 0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetContainer {
            SheetHeader(
                title: "Duration",
                subtitle: "Select how long this habit should last.",
                isCentered: true,
                titleFont: .title3.weight(.medium)
            )
            .padding(.bottom, 16)

            HStack(spacing: 24) {
                Picker("Hours", selection: $hours) {
                    ForEach(0..<24) { Text("\($0) h") }
                }
                .pickerStyle(.wheel)
                Picker("Minutes", selection: $minutes) {
                    ForEach(0..<60) { Text("\($0) m") }
                }
                .pickerStyle(.wheel)
            }
            ActionButton(title: "Confirm", style: .primary) {
                seconds = hours * 3600 + minutes * 60
                dismiss()
            }
        }
        .onAppear {
            let s = seconds ?? 0
            hours = s / 3600
            minutes = (s % 3600) / 60
        }
    }
}
