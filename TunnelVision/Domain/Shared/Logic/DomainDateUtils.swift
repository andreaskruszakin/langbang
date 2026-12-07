import Foundation

enum DomainDateUtils {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()

    private static let dayKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        return f
    }()

    private static let dayKeyUTCFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()

    // ISO8601DateFormatter is safe to share across threads once configured, it just isn't marked Sendable.
    nonisolated(unsafe) private static let iso8601Formatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()

    static func dayKey(for date: Date, timeZone: TimeZone? = nil) -> String {
        if let tz = timeZone {
            if tz == .current {
                return dayKeyFormatter.string(from: date)
            }
            if tz.secondsFromGMT() == 0 {
                return dayKeyUTCFormatter.string(from: date)
            }
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = tz
            return formatter.string(from: date)
        }
        return dayKeyFormatter.string(from: date)
    }

    static func date(fromDayKey dayKey: String, timeZone: TimeZone? = nil) -> Date? {
        if let tz = timeZone {
            if tz == .current {
                return dayKeyFormatter.date(from: dayKey)
            }
            if tz.secondsFromGMT() == 0 {
                return dayKeyUTCFormatter.date(from: dayKey)
            }
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = tz
            return formatter.date(from: dayKey)
        }
        return dayKeyFormatter.date(from: dayKey)
    }

    static func startOfDay(for date: Date, timeZone: TimeZone) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return calendar.date(from: comps)
    }

    static func midnightUTC(for date: Date) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = .autoupdatingCurrent
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return calendar.date(from: components) ?? date
    }

    static func secondsSinceMidnight(_ time: String) -> Int? {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count >= 2 else { return nil }
        let hour = parts[0]
        let minute = parts[1]
        let second = parts.count > 2 ? parts[2] : 0
        return hour * 3600 + minute * 60 + second
    }

    static func formatTimeRange(from: Date, to: Date, timeZone: TimeZone? = nil) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "H:mm"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone ?? .current
        return "\(formatter.string(from: from)) – \(formatter.string(from: to))"
    }

    static func iso8601String(for date: Date) -> String {
        iso8601Formatter.string(from: date)
    }
}

enum DomainDayKeyUtils {
    static func isYesterday(_ dayKey: String, relativeTo referenceKey: String) -> Bool {
        guard let refDate = DomainDateUtils.date(fromDayKey: referenceKey),
              let myDate = DomainDateUtils.date(fromDayKey: dayKey) else { return false }

        let calendar = DomainDateUtils.calendar
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: refDate) else { return false }
        return calendar.isDate(myDate, inSameDayAs: yesterday)
    }

    static func daysBetween(_ startKey: String, _ endKey: String) -> Int {
        guard let startDate = DomainDateUtils.date(fromDayKey: startKey),
              let endDate = DomainDateUtils.date(fromDayKey: endKey) else { return 0 }
        let components = DomainDateUtils.calendar.dateComponents([.day], from: startDate, to: endDate)
        return components.day ?? 0
    }

    static func nextDayKey(_ dayKey: String) -> String? {
        guard let date = DomainDateUtils.date(fromDayKey: dayKey),
              let next = DomainDateUtils.calendar.date(byAdding: .day, value: 1, to: date) else { return nil }
        return DomainDateUtils.dayKey(for: next)
    }

    static func previousDayKey(_ dayKey: String) -> String? {
        guard let date = DomainDateUtils.date(fromDayKey: dayKey),
              let prev = DomainDateUtils.calendar.date(byAdding: .day, value: -1, to: date) else { return nil }
        return DomainDateUtils.dayKey(for: prev)
    }
}
