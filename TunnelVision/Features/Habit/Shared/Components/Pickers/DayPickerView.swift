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
                    let isSelected = selectedDays.contains(day)
                    Button(action: { toggle(day) }) {
                        Text(labels[idx])
                            .font(.headline)
                            .foregroundStyle(isSelected ? .black : .white.opacity(0.6))
                            .frame(width: 40, height: 40)
                            .background(isSelected ? Color.white : Color.clear)
                            .clipShape(Circle())
                            .overlay(
                                Circle()
                                    .stroke(
                                        style: StrokeStyle(
                                            lineWidth: isSelected ? 0 : 2,
                                            dash: [4, 3]
                                        )
                                    )
                                    .foregroundStyle(.white.opacity(0.3))
                            )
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
        if days.isEmpty { return "Select days" }
        if days.count == 7 { return "Every day" }
        let weekdays: Set<Int> = [1,2,3,4,5]
        let weekends: Set<Int> = [6,7]
        if days == weekdays { return "Weekdays" }
        if days == weekends { return "Weekends" }
        if days.count == 1 {
            return dayName(for: days.first!)
        }
        // Show abbreviated day names for 2-3 days, otherwise just "Custom"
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
