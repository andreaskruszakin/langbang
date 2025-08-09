import SwiftUI

// MARK: - Mock Data Models
struct VisionPost: Identifiable {
    let id = UUID()
    let date: Date
    let image: UIImage
    let visionTitle: String
}

// MARK: - Helper Views
struct CalendarDayView: View {
    let day: Int
    let hasPost: Bool
    let isToday: Bool
    let isSelected: Bool
    let postImage: UIImage?
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            ZStack {
                if hasPost && postImage != nil {
                    // Post thumbnail background
                    Image(uiImage: postImage!)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 40, height: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    // Regular day background
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.clear)
                        .frame(width: 40, height: 40)
                }
                
                // Selected day indicator (white circle)
                if isSelected {
                    Circle()
                        .stroke(Color.white, lineWidth: 2)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.white.opacity(0.2)))
                }
                
                // Day number
                Text("\(day)")
                    .font(.system(size: 18, weight: isToday ? .bold : .regular))
                    .foregroundColor(isSelected ? .black : .white)
            }
            .frame(width: 40, height: 40)
        }
    }
}

struct MonthHeaderView: View {
    let month: String
    let year: String
    
    var body: some View {
        HStack {
            Text("\(month) \(year)")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .padding(.vertical, 8)
                .padding(.leading, 8)
            
            Spacer()
        }
    }
}

struct WeekdayHeaderView: View {
    let weekdays = ["M", "T", "W", "T", "F", "S", "S"]
    
    var body: some View {
        HStack(spacing: 0) {
            ForEach(weekdays, id: \.self) { day in
                Text(day)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.bottom, 10)
    }
}

// MARK: - Main View
struct VisionProgressView: View {
    @Environment(\.presentationMode) var presentationMode
    
    // Mock data - would be loaded from a service in a real app
    @State private var posts: [VisionPost] = []
    @State private var selectedDate: Date = Date()
    
    // Calendar state
    @State private var currentMonth: Date = Date()
    @State private var nextMonth: Date = Calendar.current.date(byAdding: .month, value: 1, to: Date())!
    
    // Formatted dates
    private var formattedCurrentMonth: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM yyyy"
        return formatter.string(from: currentMonth)
    }
    
    private var formattedNextMonth: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM yyyy"
        return formatter.string(from: nextMonth)
    }
    
    // Track if we're showing the current month or next month
    @State private var showingCurrentMonth = true
    
    // Generate calendar days for the given month
    private func calendarDays(for date: Date) -> [[Int?]] {
        let calendar = Calendar.current
        
        // Get start of month
        guard let monthInterval = calendar.dateInterval(of: .month, for: date),
              let monthFirstWeek = calendar.dateInterval(of: .weekOfMonth, for: monthInterval.start),
              let monthLastWeek = calendar.dateInterval(of: .weekOfMonth, for: Calendar.current.date(byAdding: .day, value: -1, to: monthInterval.end)!)
        else {
            return []
        }
        
        let monthFirstDay = calendar.component(.weekday, from: monthInterval.start) - 1
        let daysBefore = monthFirstDay == 0 ? 6 : monthFirstDay - 1 // Monday is 1 in most locales
        
        // Calculate days in month
        let days = calendar.dateComponents([.day], from: monthInterval.start, to: monthInterval.end).day!
        
        // Generate weeks
        var weeks: [[Int?]] = []
        var week: [Int?] = Array(repeating: nil, count: 7)
        
        // Add empty days for start of month
        for i in 0..<daysBefore {
            week[i] = nil
        }
        
        // Add days of month
        var currentDay = 1
        var currentWeekday = daysBefore
        
        while currentDay <= days {
            week[currentWeekday] = currentDay
            
            currentDay += 1
            currentWeekday += 1
            
            if currentWeekday > 6 {
                weeks.append(week)
                week = Array(repeating: nil, count: 7)
                currentWeekday = 0
            }
        }
        
        // Add remaining days of last week
        if currentWeekday > 0 {
            weeks.append(week)
        }
        
        return weeks
    }
    
    // Check if a day has a post
    private func hasPost(day: Int, month: Date) -> Bool {
        let calendar = Calendar.current
        guard let targetDate = calendar.date(from: calendar.dateComponents([.year, .month], from: month).applying(\.day, day)) else {
            return false
        }
        
        return posts.contains(where: { calendar.isDate($0.date, inSameDayAs: targetDate) })
    }
    
    // Get post image for a specific day
    private func postImage(day: Int, month: Date) -> UIImage? {
        let calendar = Calendar.current
        guard let targetDate = calendar.date(from: calendar.dateComponents([.year, .month], from: month).applying(\.day, day)) else {
            return nil
        }
        
        return posts.first(where: { calendar.isDate($0.date, inSameDayAs: targetDate) })?.image
    }
    
    // Is the day the current date
    private func isToday(day: Int, month: Date) -> Bool {
        let calendar = Calendar.current
        let today = Date()
        
        guard let targetDate = calendar.date(from: calendar.dateComponents([.year, .month], from: month).applying(\.day, day)) else {
            return false
        }
        
        return calendar.isDate(targetDate, inSameDayAs: today)
    }
    
    // Is the day selected
    private func isSelected(day: Int, month: Date) -> Bool {
        let calendar = Calendar.current
        
        guard let targetDate = calendar.date(from: calendar.dateComponents([.year, .month], from: month).applying(\.day, day)) else {
            return false
        }
        
        return calendar.isDate(targetDate, inSameDayAs: selectedDate)
    }
    
    // Select a specific day
    private func selectDay(day: Int, month: Date) {
        let calendar = Calendar.current
        if let targetDate = calendar.date(from: calendar.dateComponents([.year, .month], from: month).applying(\.day, day)) {
            selectedDate = targetDate
        }
    }
    
    // Filter posts for the selected date
    private var selectedDatePosts: [VisionPost] {
        let calendar = Calendar.current
        return posts.filter { calendar.isDate($0.date, inSameDayAs: selectedDate) }
    }
    
    // Filter posts for the current week
    private var currentWeekPosts: [VisionPost] {
        let calendar = Calendar.current
        let today = Date()
        guard let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: today)) else {
            return []
        }
        
        guard let weekEnd = calendar.date(byAdding: .day, value: 6, to: weekStart) else {
            return []
        }
        
        return posts.filter { post in
            let postDate = post.date
            return postDate >= weekStart && postDate <= weekEnd
        }
    }
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                HStack {
                    Button(action: {
                        presentationMode.wrappedValue.dismiss()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title2)
                            .foregroundColor(.white)
                            .padding()
                    }
                    
                    Spacer()
                    
                    Text("Progress")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    // Empty space to balance the header
                    Image(systemName: "chevron.left")
                        .font(.title2)
                        .foregroundColor(.clear)
                        .padding()
                }
                
                // Current Month Calendar
                VStack(alignment: .leading, spacing: 0) {
                    MonthHeaderView(month: formattedCurrentMonth.components(separatedBy: " ")[0], 
                                   year: formattedCurrentMonth.components(separatedBy: " ")[1])
                    
                    WeekdayHeaderView()
                    
                    // Calendar grid
                    VStack(spacing: 20) {
                        ForEach(calendarDays(for: currentMonth), id: \.self) { week in
                            HStack(spacing: 0) {
                                ForEach(0..<7, id: \.self) { index in
                                    if let day = week[index] {
                                        CalendarDayView(
                                            day: day,
                                            hasPost: hasPost(day: day, month: currentMonth),
                                            isToday: isToday(day: day, month: currentMonth),
                                            isSelected: isSelected(day: day, month: currentMonth),
                                            postImage: postImage(day: day, month: currentMonth),
                                            onTap: { selectDay(day: day, month: currentMonth) }
                                        )
                                        .frame(maxWidth: .infinity)
                                    } else {
                                        // Empty space for days not in this month
                                        Color.clear
                                            .frame(width: 40, height: 40)
                                            .frame(maxWidth: .infinity)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                }
                .padding(.top, 12)
                
                Spacer(minLength: 20)
                
                // Next Month Calendar
                VStack(alignment: .leading, spacing: 0) {
                    MonthHeaderView(month: formattedNextMonth.components(separatedBy: " ")[0], 
                                   year: formattedNextMonth.components(separatedBy: " ")[1])
                    
                    WeekdayHeaderView()
                    
                    // Calendar grid
                    VStack(spacing: 20) {
                        ForEach(calendarDays(for: nextMonth), id: \.self) { week in
                            HStack(spacing: 0) {
                                ForEach(0..<7, id: \.self) { index in
                                    if let day = week[index] {
                                        CalendarDayView(
                                            day: day,
                                            hasPost: hasPost(day: day, month: nextMonth),
                                            isToday: isToday(day: day, month: nextMonth),
                                            isSelected: isSelected(day: day, month: nextMonth),
                                            postImage: postImage(day: day, month: nextMonth),
                                            onTap: { selectDay(day: day, month: nextMonth) }
                                        )
                                        .frame(maxWidth: .infinity)
                                    } else {
                                        // Empty space for days not in this month
                                        Color.clear
                                            .frame(width: 40, height: 40)
                                            .frame(maxWidth: .infinity)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                }
                
                // Bottom thumbnails panel
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(currentWeekPosts) { post in
                            Image(uiImage: post.image)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 80, height: 80)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(Color.white, lineWidth: 1)
                                )
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 20)
                }
                .background(Color.black.opacity(0.3))
            }
        }
        .onAppear {
            // Generate mock data
            generateMockData()
        }
    }
    
    private func generateMockData() {
        // Use system images as placeholders for posts
        let placeholderImages = [
            UIImage(systemName: "photo.fill")!,
            UIImage(systemName: "figure.hiking")!,
            UIImage(systemName: "figure.run")!,
            UIImage(systemName: "figure.outdoor.cycle")!,
            UIImage(systemName: "figure.boxing")!
        ]
        
        let calendar = Calendar.current
        
        // Create some posts in the current month
        let today = Date()
        let daysInCurrentMonth = calendar.range(of: .day, in: .month, for: today)?.count ?? 30
        
        // Add some random posts for current month
        var mockPosts: [VisionPost] = []
        
        // Add posts for the first 9 days of next month
        for day in 1...9 {
            if day == 4 { continue } // Skip day 4
            
            if let date = calendar.date(from: calendar.dateComponents([.year, .month], from: nextMonth).applying(\.day, day)) {
                mockPosts.append(
                    VisionPost(
                        date: date,
                        image: placeholderImages[Int.random(in: 0..<placeholderImages.count)],
                        visionTitle: "Workout \(day)"
                    )
                )
            }
        }
        
        // Add today's post
        mockPosts.append(
            VisionPost(
                date: today,
                image: UIImage(systemName: "figure.strengthtraining.traditional")!,
                visionTitle: "Today's Workout"
            )
        )
        
        self.posts = mockPosts
        
        // Set selected date to today
        self.selectedDate = today
    }
}

// Helper extension for DateComponents
extension DateComponents {
    func applying(_ component: WritableKeyPath<DateComponents, Int?>, _ value: Int) -> DateComponents {
        var new = self
        new[keyPath: component] = value
        return new
    }
}

// Preview
struct VisionProgressView_Previews: PreviewProvider {
    static var previews: some View {
        VisionProgressView()
    }
} 