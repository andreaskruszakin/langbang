import SwiftUI

struct FrequencyPerWeekPickerView: View {
    @Binding var frequencyPerWeek: Int
    let isSelected: Bool
    let onSelect: () -> Void

    private let values = Array(1...6)
    private let accent = Color.white

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(isSelected ? "\(frequencyPerWeek) times per week" : "Frequency per week")
                    .font(.system(.title3))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 0)

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(accent)
                        .transition(.opacity.combined(with: .scale))
                }
            }

            if isSelected {
                HStack(spacing: 8) {
                    ForEach(values, id: \.self) { value in
                        frequencyChip(value)
                    }
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.clear.glassTint())
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(isSelected ? accent.opacity(0.5) : Color.clear, lineWidth: 2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .onTapGesture {
            onSelect()
        }
        .accessibilityAddTraits(.isButton)
        .animation(.snappy(duration: 0.28, extraBounce: 0.02), value: isSelected)
    }

    private func frequencyChip(_ value: Int) -> some View {
        let selected = frequencyPerWeek == value

        return Button {
            frequencyPerWeek = value
        } label: {
            Text("\(value)")
                .font(.headline)
                .foregroundStyle(selected ? .black : .white.opacity(0.6))
                .frame(width: 40, height: 40)
                .background(selected ? Color.white : Color.clear)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(
                            style: StrokeStyle(
                                lineWidth: selected ? 0 : 2,
                                dash: [4, 3]
                            )
                        )
                        .foregroundStyle(.white.opacity(0.3))
                )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    @Previewable @State var value: Int = 3
    @Previewable @State var selected: Bool = true

    VStack(spacing: 16) {
        FrequencyPerWeekPickerView(
            frequencyPerWeek: $value,
            isSelected: selected,
            onSelect: { selected = true }
        )

        FrequencyPerWeekPickerView(
            frequencyPerWeek: $value,
            isSelected: false,
            onSelect: { selected = false }
        )
    }
    .preferredColorScheme(.dark)
    .padding()
    .background(Color.black)
}
