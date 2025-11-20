import SwiftUI

struct DayPickerView: View {
    @Binding var selectedDays: Set<Int>
    private let labels = ["M","T","W","T","F","S","S"]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("On these days:").font(.system(.title3))
                Spacer()
                Text(DaySelectionFormatter.label(for: selectedDays))
                    .font(.system(.callout))
                    .foregroundStyle(.gray)
            }
            HStack(spacing: 8) {
                ForEach(0..<7) { idx in
                    let day = idx + 1
                    Button(action: { toggle(day) }) {
                        Text(labels[idx]).font(.headline).foregroundStyle(selectedDays.contains(day) ? .black : .white)
                            .frame(width: 40, height: 40)
                            .background(selectedDays.contains(day) ? Color.white : Color.white.opacity(0.15))
                            .clipShape(Circle())
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(Color.clear.glassTint())
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func toggle(_ day: Int) { if selectedDays.contains(day) { selectedDays.remove(day) } else { selectedDays.insert(day) } }
}

enum DaySelectionFormatter {
    static func label(for days: Set<Int>) -> String {
        if days.isEmpty { return "None" }
        if days.count == 7 { return "Every day" }
        let weekdays: Set<Int> = [1,2,3,4,5]
        let weekends: Set<Int> = [6,7]
        if days == weekdays { return "Weekdays" }
        if days == weekends { return "Weekends" }
        if days.count == 1 {
            return dayName(for: days.first!)
        }
        return "Custom (\(days.count))"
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
}
