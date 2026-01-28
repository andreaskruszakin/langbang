import SwiftUI

// MARK: - DisableHabitSheet

struct DisableHabitSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedDays: Int = 1

    let onDisableForDays: (Int) -> Void
    let onDisableIndefinitely: () -> Void

    private let dayOptions = Array(1...14)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Set disable duration")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(.white)
            
            Text("This habit will automatically re-enable when the time ends, or you can turn it back on anytime.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)
            
            ZStack {
                Picker("Days", selection: $selectedDays) {
                    ForEach(dayOptions, id: \.self) { day in
                        Text("\(day)")
                            .tag(day)
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 180)
                
                Text(selectedDays == 1 ? "day" : "days")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .offset(x: 32)
            }
            
            ActionButton(
                title: primaryButtonTitle,
                style: .primary
            ) {
                onDisableForDays(selectedDays)
                dismiss()
            }
            
            ActionButton(
                title: "Disable indefinitely",
                style: .secondary
            ) {
                onDisableIndefinitely()
                dismiss()
            }
            
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.top, 32)
        .presentationDetents([.fraction(0.6)])
        .presentationBackground(.clear)
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    private func dayLabel(for day: Int) -> String {
        day == 1 ? "1 day" : "\(day) days"
    }

    private var primaryButtonTitle: String {
        selectedDays == 1 ? "Disable for 1 day" : "Disable for \(selectedDays) days"
    }
}

// MARK: - Preview

#Preview {
    Color.black
        .sheet(isPresented: .constant(true)) {
            DisableHabitSheet(
                onDisableForDays: { _ in },
                onDisableIndefinitely: { }
            )
        }
        .preferredColorScheme(.dark)
}
