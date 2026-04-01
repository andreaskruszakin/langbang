import SwiftUI

/// Reminder section for Track and Timer habits.
/// Shows a toggle row; when enabled, smoothly animates in a time picker.
struct ReminderEditorView: View {
    @Binding var reminderOn: Bool
    @Binding var reminderAt: DateComponents?

    @State private var selectedTime: Date = Date.now

    var body: some View {
        VStack(spacing: 0) {
            // Toggle row
            HStack {
                Text("Reminder")
                Spacer()
                Toggle("", isOn: $reminderOn.animation(.easeInOut(duration: 0.25)))
                    .labelsHidden()
                    .tint(.green)
            }
            .font(.system(.title3))
            .foregroundStyle(.primary)
            .padding(.vertical, 16)

            // Time picker - animate in/out
            if reminderOn {
                Rectangle()
                    .fill(Color.white.opacity(0.2))
                    .frame(height: 1)

                timeRow
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(Color.clear.glassTint())
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .onAppear { initializeTime() }
        .onChange(of: selectedTime) { _, newValue in
            syncToComponents(newValue)
        }
    }

    // MARK: - Time Row

    private var timeRow: some View {
        HStack {
            Text("Time")
                .font(.system(.title3))
            Spacer()
            DatePicker(
                "",
                selection: $selectedTime,
                displayedComponents: .hourAndMinute
            )
            .labelsHidden()
            .datePickerStyle(.compact)
            .tint(.green)
        }
        .padding(.vertical, 16)
    }

    // MARK: - Helpers

    private func initializeTime() {
        guard let comps = reminderAt,
              let hour = comps.hour,
              let minute = comps.minute else {
            // Default to 9:00 AM
            var defaultComps = Calendar.current.dateComponents([.year, .month, .day], from: Date.now)
            defaultComps.hour = 9
            defaultComps.minute = 0
            if let date = Calendar.current.date(from: defaultComps) {
                selectedTime = date
                syncToComponents(date)
            }
            return
        }
        var compsWithDate = Calendar.current.dateComponents([.year, .month, .day], from: Date.now)
        compsWithDate.hour = hour
        compsWithDate.minute = minute
        if let date = Calendar.current.date(from: compsWithDate) {
            selectedTime = date
        }
    }

    private func syncToComponents(_ date: Date) {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        reminderAt = comps
    }
}

#if DEBUG
#Preview("Reminder On") {
    struct PreviewWrapper: View {
        @State private var on = true
        @State private var at: DateComponents? = DateComponents(hour: 20, minute: 0)
        var body: some View {
            ReminderEditorView(reminderOn: $on, reminderAt: $at)
                .padding()
                .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192))
        }
    }
    return PreviewWrapper()
        .preferredColorScheme(.dark)
}

#Preview("Reminder Off") {
    struct PreviewWrapper: View {
        @State private var on = false
        @State private var at: DateComponents?
        var body: some View {
            ReminderEditorView(reminderOn: $on, reminderAt: $at)
                .padding()
                .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192))
        }
    }
    return PreviewWrapper()
        .preferredColorScheme(.dark)
}
#endif

