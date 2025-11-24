import SwiftUI

// MARK: - Horizontal day picker with tiny gauge above each date

struct DayCalendarView: View {
    @Binding var selectedDate: Date
    @ObservedObject var progressStore: DayProgressStore
    var dayCount: Int = 7
    var weeksBefore: Int = 1
    var weeksAfter: Int = 1
    @State private var weekScrollDate: Date?
    @State private var isProgrammaticScroll: Bool = false

    private var weekStarts: [Date] {
        var cal = Date.tv_calendar
        cal.firstWeekday = 2 // Monday
        let thisWeekStart = monday(of: Date())
        return (-weeksBefore...weeksAfter).compactMap { cal.date(byAdding: .day, value: $0*7, to: thisWeekStart) }
    }

    private func days(for weekStart: Date) -> [Date] {
        let cal = Date.tv_calendar
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: weekStart) }
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(weekStarts, id: \.self) { start in
                        HStack(spacing: 0) {
                            ForEach(days(for: start), id: \.self) { day in
                                dayCell(day)
                            }
                        }
                        .frame(width: geo.size.width)
                        .id(start)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $weekScrollDate, anchor: .center)
            .onAppear { weekScrollDate = monday(of: Date()) }
            .onChange(of: weekScrollDate) { _, newValue in
                guard let start = newValue else { return }
                if isProgrammaticScroll { isProgrammaticScroll = false; return }
                let todayStart = monday(of: Date())
                withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                    if start == todayStart {
                        selectedDate = Date().tv_midnightUTC()
                    } else if start < todayStart {
                        let cal = Date.tv_calendar
                        if let sunday = cal.date(byAdding: .day, value: 6, to: start) { selectedDate = sunday }
                    } else {
                        selectedDate = start
                    }
                }
            }
        }
        .frame(height: 64)
        .padding(.vertical, 12) // overall top/bottom spacing around the whole control
    }

    private func dayCell(_ day: Date) -> some View {
        let key = day.tv_dayKey()
        let ratio = progressStore.fraction(for: key)
#if DEBUG
        print("[GaugeView] dayKey=\(key) ratio=\(String(format: "%.2f", ratio))")
#endif
        let isSelected = Date.tv_calendar.isDate(day, inSameDayAs: selectedDate)
        return VStack(spacing: 1) {
            gaugeView(ratio: ratio, isSelected: isSelected)
                .frame(width: 20, height: 4)
                .animation(.spring(response: 0.35, dampingFraction: 0.9), value: ratio)
            Text(dayFormatter.string(from: day))
                .font(.title3.weight(.medium))
                .foregroundStyle(isSelected ? .white : .gray)
            Text(weekdayFormatter.string(from: day).uppercased())
                .font(.caption2.weight(.medium))
                .foregroundStyle(isSelected ? .red : .gray)
                .padding(.top, 1)
        }
        .frame(width: 35)
        .padding(.vertical, 8)
        .padding(.horizontal, 8)
        .overlay(
            Group {
                if isSelected {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(.tertiary, lineWidth: 1) // draw inside to avoid clipping
                } else {
                    Color.clear
                }
            }
        )
        .onTapGesture {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) { selectedDate = day }
        }
    }

    private var dayFormatter: DateFormatter { let f = DateFormatter(); f.dateFormat = "d"; return f }
    private var weekdayFormatter: DateFormatter { let f = DateFormatter(); f.dateFormat = "E"; return f }

    // Simple capsule gauge; fill is white when selected, gray when not
    private func gaugeView(ratio: Double, isSelected: Bool) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.white.opacity(0.18))
            GeometryReader { geo in
                let w = max(0, min(1, ratio)) * geo.size.width
                Capsule()
                    .fill(isSelected ? Color.white : Color.gray)
                    .frame(width: w)
            }
        }
        .clipShape(Capsule())
    }

    private func monday(of date: Date) -> Date {
        var cal = Date.tv_calendar
        cal.firstWeekday = 2
        let base = date.tv_midnightUTC()
        let weekday = cal.component(.weekday, from: base)
        let mondayIndex = ((weekday + 5) % 7) + 1
        return cal.date(byAdding: .day, value: -(mondayIndex - 1), to: base) ?? base
    }
}

#Preview {
    let store = DayProgressStore()
    store.update(progresses: [
        DayProgress(dayKey: Date().tv_dayKey(), total: 3, completed: 2),
        DayProgress(dayKey: Date.tv_calendar.date(byAdding: .day, value: 1, to: Date())?.tv_dayKey() ?? "", total: 4, completed: 1)
    ])
    return DayCalendarView(selectedDate: .constant(Date()), progressStore: store)
        .preferredColorScheme(.dark)
}
