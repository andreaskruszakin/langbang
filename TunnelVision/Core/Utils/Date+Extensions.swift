import Foundation

// MARK: - Date Extensions

public extension Date {
    static let tv_calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()

    func tv_dayKey(timeZone: TimeZone? = nil) -> String {
        if let tz = timeZone {
            return self.toDayKey(timeZone: tz)
        }
        return self.toDayKey()
    }

    func tv_midnightUTC() -> Date {
        let calendar = Date.tv_calendar
        let components = calendar.dateComponents([.year, .month, .day], from: self)
        return calendar.date(from: components) ?? self
    }
    
    func toDayKey() -> String {
        AppFormatters.dayKey.string(from: self)
    }
    
    func toDayKey(timeZone: TimeZone) -> String {
        if timeZone == .current {
            return AppFormatters.dayKey.string(from: self)
        }
        if timeZone.identifier == "UTC" || timeZone.secondsFromGMT() == 0 {
            return AppFormatters.dayKeyUTC.string(from: self)
        }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        return formatter.string(from: self)
    }
    
    func toISO8601() -> String {
        AppFormatters.iso8601.string(from: self)
    }
    
    func toTimeString() -> String {
        self.formatted(.tv_time24)
    }
    
    func toTime12String() -> String {
        self.formatted(.tv_time12)
    }
    
    func toMonthDayString() -> String {
        self.formatted(.tv_monthDay)
    }
    
    func toWeekdayString() -> String {
        self.formatted(.tv_weekday)
    }
}

// MARK: - FormatStyle Extensions

public extension FormatStyle where Self == Date.FormatStyle {
    static var tv_time24: Date.FormatStyle {
        .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
    }

    static var tv_time24NoLeading: Date.FormatStyle {
        .dateTime.hour(.defaultDigits(amPM: .omitted)).minute(.twoDigits)
    }
    
    static var tv_time12: Date.FormatStyle {
        .dateTime.hour(.defaultDigits(amPM: .narrow)).minute(.twoDigits)
    }
    
    static var tv_monthDay: Date.FormatStyle {
        .dateTime.month(.abbreviated).day()
    }
    
    static var tv_weekday: Date.FormatStyle {
        .dateTime.weekday(.abbreviated)
    }
    
    static var tv_weekdayFull: Date.FormatStyle {
        .dateTime.weekday(.wide)
    }
}

// MARK: - String Date Extensions

public extension String {
    func dayKeyToDate() -> Date? {
        AppFormatters.dayKey.date(from: self)
    }
    
    func iso8601ToDate() -> Date? {
        if let date = AppFormatters.iso8601.date(from: self) { return date }
        if let date = AppFormatters.iso8601NoFraction.date(from: self) { return date }
        return nil
    }
    
    func iso8601ToDateOrNow() -> Date {
        iso8601ToDate() ?? Date.now
    }
    
    func isYesterday(relativeTo referenceKey: String) -> Bool {
        guard let refDate = referenceKey.dayKeyToDate(),
              let myDate = self.dayKeyToDate() else { return false }
        
        let calendar = Date.tv_calendar
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: refDate) else { return false }
        
        return calendar.isDate(myDate, inSameDayAs: yesterday)
    }
    
    func daysBetween(to endKey: String) -> Int {
        guard let startDate = self.dayKeyToDate(),
              let endDate = endKey.dayKeyToDate() else { return 0 }
        
        let components = Date.tv_calendar.dateComponents([.day], from: startDate, to: endDate)
        return components.day ?? 0
    }
    
    var nextDayKey: String? {
        guard let date = self.dayKeyToDate(),
              let next = Date.tv_calendar.date(byAdding: .day, value: 1, to: date) else { return nil }
        return next.toDayKey()
    }
    
    var previousDayKey: String? {
        guard let date = self.dayKeyToDate(),
              let prev = Date.tv_calendar.date(byAdding: .day, value: -1, to: date) else { return nil }
        return prev.toDayKey()
    }
}

// MARK: - DayKeyUtils

public enum DayKeyUtils {
    public static func dayKey(_ date: Date, timeZone: TimeZone? = nil) -> String {
        return date.toDayKey(timeZone: timeZone ?? .current)
    }
    
    /// True for a real date written exactly as `yyyy-MM-dd`. The shape is checked first because
    /// `DateFormatter` is lenient and would also accept keys like `2025-1-1`.
    public static func isValid(_ key: String) -> Bool {
        guard key.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil else { return false }
        return AppFormatters.dayKey.date(from: key) != nil
    }
    
    public static func sanitize(_ key: String) -> String {
        return key.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    public static func normalize(_ keys: [String]) -> [String] {
        return Array(Set(keys.map { sanitize($0) }.filter(isValid))).sorted()
    }
}
