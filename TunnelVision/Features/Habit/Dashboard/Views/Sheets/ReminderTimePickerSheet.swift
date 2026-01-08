import SwiftUI

struct ReminderTimePickerSheet: View {
    enum FieldKind { case from, to }

    let kind: FieldKind
    @Binding var components: DateComponents?
    @State private var date: Date = Date()
    @Environment(\.dismiss) private var dismiss
    private let calendar = Calendar.current

    private var title: String {
        kind == .from ? "Start Time" : "End Time"
    }

    private var subtitle: String {
        kind == .from ? "Select a start time for this habit." : "Select an end time for this habit."
    }

    var body: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 64)
            Text(title)
                .font(.title3)
                .fontWeight(.medium)
            Text(subtitle)
                .font(.body)
                .foregroundStyle(.gray)
                .multilineTextAlignment(.center)
            DatePicker("", selection: $date, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .tint(.white)
            Button("Confirm") {
                components = calendar.dateComponents([.hour, .minute], from: date)
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            Spacer(minLength: 24)
        }
        .padding(16)
        .onAppear {
            if let c = components, let d = calendar.date(from: c) { date = d }
        }
    }
}
