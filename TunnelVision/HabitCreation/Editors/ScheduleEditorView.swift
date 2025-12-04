import SwiftUI

struct ScheduleEditorView: View {
    @Binding var draft: HabitDraft
    @State private var showFromSheet: Bool = false
    @State private var showToSheet: Bool = false
    
    // Default times: 9:00 AM to 10:00 AM
    private static let defaultFromTime = DateComponents(hour: 9, minute: 0)
    private static let defaultToTime = DateComponents(hour: 10, minute: 0)

    var body: some View {
        HStack(spacing: 16) {
            TimelineDots()
            VStack(spacing: 0) {
                HStack { Text("From"); Spacer(); Text(timeText(draft.fromTime) ?? "09:00") }
                    .font(.system(.title3))
                    .foregroundStyle(.primary)
                    .padding(.vertical, 16)
                    .contentShape(Rectangle())
                    .onTapGesture { showFromSheet = true }
                Divider().background(Color.white.opacity(0.2))
                HStack { Text("To"); Spacer(); Text(timeText(draft.toTime) ?? "10:00") }
                    .font(.system(.title3))
                    .foregroundStyle(.primary)
                    .padding(.vertical, 16)
                    .contentShape(Rectangle())
                    .onTapGesture { showToSheet = true }
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(
            Color.clear.glassTint()
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .onAppear {
            // Set default times if not already set (so validation passes)
            if draft.fromTime == nil {
                draft.fromTime = Self.defaultFromTime
            }
            if draft.toTime == nil {
                draft.toTime = Self.defaultToTime
            }
        }
        .sheet(isPresented: $showFromSheet) {
            ReminderTimePickerSheet(kind: .from, components: Binding(get: { draft.fromTime }, set: { draft.fromTime = $0; draft.reminderOn = true; draft.reminderAt = $0 }))
                .presentationDetents([.height(360)])
        }
        .sheet(isPresented: $showToSheet) {
            ReminderTimePickerSheet(kind: .to, components: Binding(get: { draft.toTime }, set: { draft.toTime = $0 }))
                .presentationDetents([.height(360)])
        }
    }

    private func timeText(_ components: DateComponents?) -> String? {
        guard let h = components?.hour, let m = components?.minute else { return nil }
        let date = Calendar.current.date(from: DateComponents(hour: h, minute: m)) ?? Date()
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: date)
    }
}

struct TimelineDots: View {
    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "circle.fill")
                .font(.system(size: 10))
                .foregroundStyle(.gray)
                .frame(width: 10, height: 10)
            VStack(spacing: 4) {
                ForEach(0..<6) { _ in
                    Capsule()
                        .fill(Color.gray.opacity(0.6))
                        .frame(width: 1, height: 4)
                }
            }
            Image(systemName: "circle")
                .font(.system(size: 10))
                .foregroundStyle(.gray)
                .frame(width: 10, height: 10)
        }
    }
}


