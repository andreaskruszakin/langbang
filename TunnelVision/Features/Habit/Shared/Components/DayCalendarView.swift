import SwiftUI
import Observation

// MARK: - Horizontal day picker with tiny gauge above each date

struct DayCalendarView: View {
    @Binding var selectedDate: Date
    @Bindable var progressStore: DayProgressStore
    var weeksBefore: Int = 1
    var weeksAfter: Int = 1
    @State private var weekScrollDate: Date?

    // Pre-compute week starts once
    private var weekStarts: [Date] {
        let thisWeekStart = Self.monday(of: Date())
        return (-weeksBefore...weeksAfter).compactMap {
            Date.tv_calendar.date(byAdding: .day, value: $0 * 7, to: thisWeekStart)
        }
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(weekStarts, id: \.self) { start in
                        WeekRow(
                            weekStart: start,
                            selectedDate: $selectedDate,
                            progressStore: progressStore,
                            width: geo.size.width
                        )
                        .id(start)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $weekScrollDate, anchor: .center)
            .onAppear {
                // Scroll to the week containing the selected date
                weekScrollDate = Self.monday(of: selectedDate)
            }
            .onChange(of: selectedDate) { _, newDate in
                // When selected date changes, scroll to its week if needed
                let newWeekStart = Self.monday(of: newDate)
                if weekScrollDate != newWeekStart {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                        weekScrollDate = newWeekStart
                    }
                }
            }
            .onChange(of: weekScrollDate) { _, newWeek in
                // When user pages horizontally, snap selectedDate to that week's start
                guard let newWeek else { return }
                let currentWeekStart = Self.monday(of: selectedDate)
                if currentWeekStart != newWeek {
                    let today = Date()
                    let todayWeekStart = Self.monday(of: today)
                    if newWeek == todayWeekStart {
                        // Current week: snap to today
                        selectedDate = today
                    } else if newWeek < todayWeekStart {
                        // Previous week: snap to its Sunday
                        selectedDate = Self.sunday(of: newWeek)
                    } else {
                        // Next/future week: snap to its Monday
                        selectedDate = newWeek
                    }
                }
            }
        }
        .frame(height: 64)
        .padding(.vertical, 12)
    }

    fileprivate static func monday(of date: Date) -> Date {
        var cal = Date.tv_calendar
        cal.firstWeekday = 2
        let base = date.tv_midnightUTC()
        let weekday = cal.component(.weekday, from: base)
        let mondayIndex = ((weekday + 5) % 7) + 1
        return cal.date(byAdding: .day, value: -(mondayIndex - 1), to: base) ?? base
    }

    fileprivate static func sunday(of date: Date) -> Date {
        var cal = Date.tv_calendar
        cal.firstWeekday = 2
        let mon = monday(of: date)
        return cal.date(byAdding: .day, value: 6, to: mon) ?? mon
    }
}

// MARK: - Week Row (7 day cells)

private struct WeekRow: View {
    let weekStart: Date
    @Binding var selectedDate: Date
    @Bindable var progressStore: DayProgressStore
    let width: CGFloat

    private var days: [Date] {
        (0..<7).compactMap { Date.tv_calendar.date(byAdding: .day, value: $0, to: weekStart) }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days, id: \.self) { day in
                DayCellView(
                    day: day,
                    selectedDate: $selectedDate,
                    progressStore: progressStore
                )
            }
        }
        .frame(width: width)
    }
}

// MARK: - Individual Day Cell (Equatable for diffing)

private struct DayCellView: View, Equatable {
    let day: Date
    @Binding var selectedDate: Date
    @Bindable var progressStore: DayProgressStore

    // Cache the day key to avoid repeated computation
    private var dayKey: String { day.tv_dayKey() }

    static func == (lhs: DayCellView, rhs: DayCellView) -> Bool {
        // Only re-render if day, selection status, or progress changes
        let lhsSelected = Date.tv_calendar.isDate(lhs.day, inSameDayAs: lhs.selectedDate)
        let rhsSelected = Date.tv_calendar.isDate(rhs.day, inSameDayAs: rhs.selectedDate)
        let lhsRatio = lhs.progressStore.fraction(for: lhs.day.tv_dayKey())
        let rhsRatio = rhs.progressStore.fraction(for: rhs.day.tv_dayKey())
        return lhs.day == rhs.day && lhsSelected == rhsSelected && lhsRatio == rhsRatio
    }

    var body: some View {
        let isSelected = Date.tv_calendar.isDate(day, inSameDayAs: selectedDate)
        let isToday = Date.tv_calendar.isDateInToday(day)

        VStack(spacing: 1) {
            if isToday && !isSelected {
                Circle()
                    .fill(Color.red)
                    .frame(width: 6, height: 6)
                    .padding(.bottom, 2)
            } else {
                Color.clear
                    .frame(width: 6, height: 6)
                    .padding(.bottom, 2)
            }

            Text(DayCellFormatters.day.string(from: day))
                .font(.title3.weight(.medium))
                .foregroundStyle(isSelected ? .white : .gray)

            Text(DayCellFormatters.weekday.string(from: day).uppercased())
                .font(.caption2.weight(.medium))
                .foregroundStyle(isSelected ? .red : .gray)
                .padding(.top, 1)

            // Bottom spacer to mirror the gauge height
            Color.clear
                .frame(width: 20, height: 8)
        }
        .frame(width: 35)
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(.tertiary, lineWidth: 1)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                selectedDate = day
            }
        }
    }
}

// MARK: - Cached DateFormatters (avoid recreation)

private enum DayCellFormatters {
    static let day: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d"
        return f
    }()
    static let weekday: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "E"
        return f
    }()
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
