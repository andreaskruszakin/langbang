import SwiftUI

struct DayPickerView: View {
    @Binding var selectedDays: Set<Int>
    let isSelected: Bool
    let onSelect: () -> Void

    private let dayLabels = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
    private let accent = Color.white

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(isSelected ? DaySelectionFormatter.label(for: selectedDays) : "Specific days of the week")
                    .font(.system(.title3))
                    .foregroundStyle(.white)
                    .lineLimit(1)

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
                    ForEach(1...7, id: \.self) { day in
                        dayChip(day)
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

    private func dayChip(_ day: Int) -> some View {
        let selected = selectedDays.contains(day)

        return Button {
            toggle(day)
        } label: {
            Text(dayLabels[day - 1])
                .font(.system(size: 17, weight: .semibold))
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

    private func toggle(_ day: Int) {
        if selectedDays.contains(day) {
            if selectedDays.count == 1 { return }
            selectedDays.remove(day)
        } else {
            selectedDays.insert(day)
        }
    }
}

enum DaySelectionFormatter {
    static func label(for days: Set<Int>) -> String {
        if days.isEmpty { return "Select days" }
        if days.count == 7 { return "Every day" }
        let weekdays: Set<Int> = [1, 2, 3, 4, 5]
        let weekends: Set<Int> = [6, 7]
        if days == weekdays { return "Weekdays" }
        if days == weekends { return "Weekends" }
        if days.count == 1 {
            return dayName(for: days.first!)
        }
        if days.count <= 3 {
            let sorted = days.sorted()
            let abbrevs = sorted.map { dayAbbrev(for: $0) }
            return abbrevs.joined(separator: ", ")
        }
        return "Custom"
    }

    private static func dayName(for value: Int) -> String {
        switch value {
        case 1: return "Monday"
        case 2: return "Tuesday"
        case 3: return "Wednesday"
        case 4: return "Thursday"
        case 5: return "Friday"
        case 6: return "Saturday"
        case 7: return "Sunday"
        default: return "Custom"
        }
    }

    private static func dayAbbrev(for value: Int) -> String {
        switch value {
        case 1: return "Mon"
        case 2: return "Tue"
        case 3: return "Wed"
        case 4: return "Thu"
        case 5: return "Fri"
        case 6: return "Sat"
        case 7: return "Sun"
        default: return ""
        }
    }
}
