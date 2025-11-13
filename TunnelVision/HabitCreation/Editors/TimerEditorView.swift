import SwiftUI

struct TimerEditorView: View {
    @Binding var draft: HabitDraft
    @State private var showTimerPicker: Bool = false
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Duration").font(.system(.title3))
                Spacer()
                Button(action: { showTimerPicker = true }) {
                    HStack(spacing: 4) {
                        Text(durationText(draft.durationSeconds ?? 0)).foregroundStyle(.gray)
                        Image(systemName: "chevron.right").foregroundStyle(.gray)
                    }
                }
            }
            .padding(.vertical, 16)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(Color.clear.glassTint())
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .sheet(isPresented: $showTimerPicker) {
            TimerDurationPickerSheet(seconds: Binding(get: { draft.durationSeconds }, set: { draft.durationSeconds = $0 }))
                .presentationDetents([.height(320)])
        }
    }

    private func durationText(_ seconds: Int) -> String {
        guard seconds > 0 else { return "Set" }
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        if h > 0 { return "\(h)h \(m)m" }
        return "\(m)m"
    }
}


