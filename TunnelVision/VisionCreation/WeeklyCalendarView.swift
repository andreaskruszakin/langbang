import SwiftUI

struct WeeklyCalendarView: View {
    // Calculate dates for the week
    private var weekDates: [(day: Int, name: String, isToday: Bool)] {
        let calendar = Calendar.current
        let today = Date()
        let weekday = calendar.component(.weekday, from: today)
        
        // Calculate the dates for the week (including today)
        return (0..<7).map { offset in
            let date = calendar.date(byAdding: .day, value: offset - weekday + 1, to: today)!
            let day = calendar.component(.day, from: date)
            let isToday = calendar.isDate(date, inSameDayAs: today)
            
            // Get weekday name
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "E"
            let dayName = dateFormatter.string(from: date).uppercased()
            
            return (day, dayName, isToday)
        }
    }
    
    @State private var dragOffset: CGFloat = 0
    @State private var currentOffset: CGFloat = 0
    
    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 16) {
                ForEach(weekDates, id: \.day) { dateInfo in
                    VStack(spacing: 4) {
                        Text("\(dateInfo.day)")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundColor(dateInfo.isToday ? .black : .white)
                        
                        Text(dateInfo.name)
                            .font(.caption)
                            .foregroundColor(dateInfo.isToday ? .black : .gray)
                    }
                    .frame(width: 50, height: 70)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(dateInfo.isToday ? Color.white : Color.clear, lineWidth: 2)
                            .background(
                                dateInfo.isToday ? 
                                    RoundedRectangle(cornerRadius: 12).fill(Color.white) : 
                                    RoundedRectangle(cornerRadius: 12).fill(Color.clear)
                            )
                    )
                }
            }
            .padding(.horizontal, 16)
            .offset(x: currentOffset + dragOffset)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        // Only respond to horizontal movement
                        if abs(value.translation.width) > abs(value.translation.height) {
                            dragOffset = value.translation.width
                        }
                    }
                    .onEnded { value in
                        // Only respond to horizontal movement
                        if abs(value.translation.width) > abs(value.translation.height) {
                            let totalWidth = CGFloat(weekDates.count * 66) // 50 width + 16 spacing
                            let maxOffset = max(0, totalWidth - geometry.size.width + 32) // 32 for padding
                            
                            currentOffset = max(-maxOffset, min(0, currentOffset + dragOffset))
                        }
                        dragOffset = 0
                    }
            )
            .animation(.easeOut(duration: 0.3), value: currentOffset)
        }
        .frame(height: 102)
        .clipped()
    }
}

#Preview {
    WeeklyCalendarView()
        .background(Color.black)
} 