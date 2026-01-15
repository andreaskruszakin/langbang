import Foundation

// MARK: - Date Helpers
//
// Uses centralized AppDateFormatters from Core/Utils/DateFormatters.swift

extension LoginStreakService {
    
    func todayDateKey() -> String {
        Date().toDayKey()
    }
    
    func isYesterday(_ dateKey: String, relativeTo today: String) -> Bool {
        guard let todayDate = today.dayKeyToDate(),
              let lastDate = dateKey.dayKeyToDate() else {
            return false
        }
        
        let calendar = Calendar.current
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: todayDate) else {
            return false
        }
        
        return calendar.isDate(lastDate, inSameDayAs: yesterday)
    }
    
    func daysBetweenDates(from startKey: String, to endKey: String) -> Int {
        guard let startDate = startKey.dayKeyToDate(),
              let endDate = endKey.dayKeyToDate() else {
            return 0
        }
        
        let calendar = Calendar.current
        let components = calendar.dateComponents([.day], from: startDate, to: endDate)
        return components.day ?? 0
    }
    
    func nextDateKey(after dateKey: String) -> String? {
        guard let date = dateKey.dayKeyToDate(),
              let nextDate = Calendar.current.date(byAdding: .day, value: 1, to: date) else {
            return nil
        }
        return nextDate.toDayKey()
    }
    
    func previousDateKey(before dateKey: String) -> String? {
        guard let date = dateKey.dayKeyToDate(),
              let prevDate = Calendar.current.date(byAdding: .day, value: -1, to: date) else {
            return nil
        }
        return prevDate.toDayKey()
    }
    
    var dateKeyFormatter: DateFormatter {
        AppDateFormatters.dayKey
    }
}

