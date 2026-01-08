import Foundation

// MARK: - Date Helpers

extension LoginStreakService {
    
    func todayDateKey() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        return formatter.string(from: Date())
    }
    
    func isYesterday(_ dateKey: String, relativeTo today: String) -> Bool {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        
        guard let todayDate = formatter.date(from: today),
              let lastDate = formatter.date(from: dateKey) else {
            return false
        }
        
        let calendar = Calendar.current
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: todayDate) else {
            return false
        }
        
        return calendar.isDate(lastDate, inSameDayAs: yesterday)
    }
    
    func daysBetweenDates(from startKey: String, to endKey: String) -> Int {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        
        guard let startDate = formatter.date(from: startKey),
              let endDate = formatter.date(from: endKey) else {
            return 0
        }
        
        let calendar = Calendar.current
        let components = calendar.dateComponents([.day], from: startDate, to: endDate)
        return components.day ?? 0
    }
    
    func nextDateKey(after dateKey: String) -> String? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        
        guard let date = formatter.date(from: dateKey),
              let nextDate = Calendar.current.date(byAdding: .day, value: 1, to: date) else {
            return nil
        }
        
        return formatter.string(from: nextDate)
    }
    
    func previousDateKey(before dateKey: String) -> String? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        
        guard let date = formatter.date(from: dateKey),
              let prevDate = Calendar.current.date(byAdding: .day, value: -1, to: date) else {
            return nil
        }
        
        return formatter.string(from: prevDate)
    }
    
    var dateKeyFormatter: DateFormatter {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = .current
        return f
    }
}

