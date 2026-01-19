import SwiftUI

/// Monthly calendar view showing streak days with continuous rounded backgrounds.
struct StreakCalendarView: View {
    @ObservedObject var viewModel: StreakDetailViewModel
    
    /// Golden streak color
    private let streakColor = LinearGradient(
        colors: [
            Color(red: 1, green: 0.72, blue: 0.26),
            Color(red: 1, green: 0.91, blue: 0.52)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
    
    /// Weekday headers (Mon-Sun)
    private let weekdays = ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]
    
    var body: some View {
        VStack(spacing: 16) {
            // Month navigation header
            monthHeader
            
            // Weekday labels
            weekdayLabels
            
            // Calendar rows with continuous streak backgrounds
            calendarRows
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
    }
    
    // MARK: - Month Header
    
    private var monthHeader: some View {
        HStack {
            Text(viewModel.monthYearString)
                .font(.system(.title3, weight: .semibold))
                .foregroundStyle(.white)
                .contentTransition(.numericText(countsDown: false))
                .animation(.spring(response: 0.6, dampingFraction: 0.75), value: viewModel.monthYearString)
            
            Spacer()
            
            HStack(spacing: 16) {
                Button(action: viewModel.previousMonth) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                }
                
                Button(action: viewModel.nextMonth) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
        }
    }
    
    // MARK: - Weekday Labels
    
    private var weekdayLabels: some View {
        HStack(spacing: 0) {
            ForEach(weekdays, id: \.self) { day in
                Text(day)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.gray)
                    .frame(maxWidth: .infinity)
            }
        }
    }
    
    // MARK: - Calendar Rows
    
    private var calendarRows: some View {
        let rows = viewModel.calendarRows
        
        return VStack(spacing: 8) {
            ForEach(rows.indices, id: \.self) { rowIndex in
                calendarRow(days: rows[rowIndex])
            }
        }
    }
    
    // MARK: - Single Row with Streak Backgrounds
    
    private func calendarRow(days: [CalendarDay]) -> some View {
        let streakGroups = findStreakGroups(in: days)
        
        return ZStack(alignment: .leading) {
            // Draw streak backgrounds first
            GeometryReader { geo in
                let cellWidth = geo.size.width / 7
                
                ForEach(streakGroups, id: \.startIndex) { group in
                    streakBackground(
                        startIndex: group.startIndex,
                        endIndex: group.endIndex,
                        cellWidth: cellWidth
                    )
                }
            }
            
            // Draw day numbers on top
            HStack(spacing: 0) {
                ForEach(days.indices, id: \.self) { index in
                    dayCell(days[index])
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(height: 44)
    }
    
    // MARK: - Streak Background
    
    private func streakBackground(startIndex: Int, endIndex: Int, cellWidth: CGFloat) -> some View {
        let x = CGFloat(startIndex) * cellWidth
        let width = CGFloat(endIndex - startIndex + 1) * cellWidth
        
        return RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(streakColor.opacity(0.2))
            .frame(width: width, height: 44)
            .offset(x: x)
    }
    
    // MARK: - Day Cell
    
    @ViewBuilder
    private func dayCell(_ day: CalendarDay) -> some View {
        if let number = day.dayNumber {
            Text("\(number)")
                .font(.system(size: 18, weight: day.isActivityDay ? .semibold : .regular))
                .foregroundStyle(dayTextColor(for: day))
                .frame(height: 44)
        } else {
            Color.clear
                .frame(height: 44)
        }
    }
    
    private func dayTextColor(for day: CalendarDay) -> any ShapeStyle {
        if day.isFuture || !day.isActivityDay {
            return Color.gray.opacity(0.5)
        } else {
            return streakColor
        }
    }
    
    // MARK: - Find Consecutive Activity Groups
    
    /// Finds consecutive groups of activity days within a row for background highlighting
    private func findStreakGroups(in days: [CalendarDay]) -> [StreakGroup] {
        var groups: [StreakGroup] = []
        var currentStart: Int? = nil
        
        for (index, day) in days.enumerated() {
            let hasActivity = day.dayNumber != nil && day.isActivityDay && !day.isFuture
            
            if hasActivity {
                if currentStart == nil {
                    currentStart = index
                }
            } else {
                if let start = currentStart {
                    groups.append(StreakGroup(startIndex: start, endIndex: index - 1))
                    currentStart = nil
                }
            }
        }
        
        // Close any remaining group at end of row
        if let start = currentStart {
            groups.append(StreakGroup(startIndex: start, endIndex: days.count - 1))
        }
        
        return groups
    }
}

// MARK: - Streak Group Model

private struct StreakGroup {
    let startIndex: Int
    let endIndex: Int
}

#Preview {
    let deps = AppDependencies()
    return ZStack {
        AppBackground()
        StreakCalendarView(
            viewModel: StreakDetailViewModel(
                streakCount: 18,
                habitRepository: deps.repositoryRegistry.habitRepository,
                sessionProvider: deps.authStore,
                loginStreakService: deps.loginStreakService
            )
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}
