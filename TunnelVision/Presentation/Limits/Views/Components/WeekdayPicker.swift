import SwiftUI

struct WeekdayPicker: View {
    @Binding var activeDays: Set<Weekday>

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Weekday.allCases, id: \.rawValue) { day in
                WeekdayToggle(
                    day: day,
                    isSelected: activeDays.contains(day),
                    onToggle: {
                        if activeDays.contains(day) {
                            activeDays.remove(day)
                        } else {
                            activeDays.insert(day)
                        }
                    }
                )
            }
        }
    }
}

// MARK: - Weekday Toggle

private struct WeekdayToggle: View {
    let day: Weekday
    let isSelected: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            Text(day.shortLabel)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isSelected ? .black : .white)
                .frame(width: 36, height: 36)
                .background(
                    Circle()
                        .fill(isSelected ? Color.white : Color.white.opacity(0.1))
                )
                .overlay {
                    Circle()
                        .stroke(Color.white.opacity(isSelected ? 0 : 0.2), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.fullLabel)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Previews

#Preview("Weekday Picker") {
    struct PreviewWrapper: View {
        @State var days: Set<Weekday> = [.monday, .wednesday, .friday]
        var body: some View {
            WeekdayPicker(activeDays: $days)
                .padding()
                .appBackground()
        }
    }
    return PreviewWrapper()
        .preferredColorScheme(.dark)
}
