import SwiftUI

struct ReminderTimePickerSheet: View {
    enum FieldKind { case from, to }

    let kind: FieldKind
    @Binding var components: DateComponents?
    @State private var date: Date = Date.now
    @State private var contentHeight: CGFloat = 360
    @Environment(\.dismiss) private var dismiss
    private let calendar = Calendar.current

    private var title: String {
        kind == .from ? "Start Time" : "End Time"
    }

    private var subtitle: String {
        kind == .from ? "Select a start time for this habit." : "Select an end time for this habit."
    }

    var body: some View {
        SheetContainer {
            VStack(spacing: 0) {
                SheetHeader(
                    title: title,
                    subtitle: subtitle,
                    isCentered: true,
                    titleFont: .title3.weight(.medium),
                    topPadding: 64
                )
                .padding(.bottom, 12)

                DatePicker("", selection: $date, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .tint(.white)
                    .frame(maxWidth: .infinity, alignment: .center)
                
                ActionButton(title: "Confirm", style: .primary) {
                    components = calendar.dateComponents([.hour, .minute], from: date)
                    dismiss()
                }
                .padding(.top, 8)

                Spacer(minLength: 20)
            }
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .background(
            GeometryReader { gp in
                Color.clear
                    .onAppear { contentHeight = clamp(gp.size.height) }
                    .onChange(of: gp.size.height) { _, newValue in
                        contentHeight = clamp(newValue)
                    }
            }
        )
        .presentationDetents([.height(contentHeight)])
        .onAppear {
            syncDateFromComponents()
        }
    }

    private func syncDateFromComponents() {
        if let c = components, let d = calendar.date(from: c) {
            date = d
            return
        }

        date = calendar.date(from: DateComponents(hour: 9, minute: 0)) ?? Date.now
    }

    private func clamp(_ height: CGFloat) -> CGFloat {
        max(320, min(420, height))
    }
}
