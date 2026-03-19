import Foundation

// MARK: - HabitTimeFormatter

public enum HabitTimeFormatter: Sendable {
    public static func prettyHM(_ seconds: TimeInterval) -> String {
        prettyHM(Int(seconds))
    }
    
    public static func prettyHM(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        if h > 0 {
            return m > 0 ? "\(h)h \(m)m" : "\(h)h"
        }
        return "\(m)m"
    }
    
    public static func startingIn(_ seconds: TimeInterval) -> String {
        guard seconds > 0 else { return "0m" }
        return prettyHM(seconds)
    }
    
    public static func hms(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
    
    public static func hms(_ seconds: TimeInterval) -> String {
        hms(Int(max(0, seconds)))
    }
    
    public static func remaining(_ seconds: TimeInterval) -> String {
        remaining(Int(max(0, seconds)))
    }
    
    public static func remaining(_ seconds: Int) -> String {
        let t = max(0, seconds)
        let h = t / 3600
        let m = (t % 3600) / 60
        let s = t % 60
        
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }
    
    public static func breakDuration(_ seconds: TimeInterval) -> String {
        remaining(seconds)
    }
}

// MARK: - HabitRecurrenceFormatter

public enum HabitRecurrenceFormatter: Sendable {
    public static func label(for days: Set<Int>, weeklyTarget: Int? = nil, placeholder: String = "") -> String {
        if let weeklyTarget, weeklyTarget > 0 {
            return "\(weeklyTarget)x/week"
        }
        if days.isEmpty { return placeholder }
        if days.count == 7 { return "Daily" }
        if days == Set([1, 2, 3, 4, 5]) { return "Weekdays" }
        if days == Set([6, 7]) { return "Weekends" }
        let names = ["", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        let sorted = days.sorted()
        if sorted.count == 1, let day = sorted.first, day >= 1 && day <= 7 {
            return "Every \(names[day])"
        }
        if sorted.count <= 3 {
            let label = sorted
                .compactMap { ($0 >= 1 && $0 <= 7) ? names[$0] : nil }
                .joined(separator: ", ")
            return label.isEmpty ? placeholder : "Every \(label)"
        }
        return "\(sorted.count)x/week"
    }
}
