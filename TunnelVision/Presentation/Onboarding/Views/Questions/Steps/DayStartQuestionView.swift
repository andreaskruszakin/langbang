import SwiftUI

/// Question step: day start time.
struct DayStartQuestionView: View {
    var title: String = "What time does your day\nusually start?"
    @Binding var selectedTime: Date
    var onContinue: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Text(title)
                .font(.title.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            DatePicker(
                "",
                selection: $selectedTime,
                displayedComponents: .hourAndMinute
            )
            .datePickerStyle(.wheel)
            .labelsHidden()
            .frame(maxWidth: .infinity)
            .frame(height: 220)
            .clipped()
            .colorScheme(.dark)

            Spacer()
            primaryCTA
        }
    }

    private var primaryCTA: some View {
        Group {
            if #available(iOS 26.0, *) {
                Button(action: onContinue) {
                    Text("Next")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .foregroundStyle(.black)
                }
                .tint(.white)
                .buttonStyle(.glassProminent)
            } else {
                Button(action: onContinue) {
                    Text("Next")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .foregroundStyle(.black)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.white)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.bottom, 24)
    }
}
