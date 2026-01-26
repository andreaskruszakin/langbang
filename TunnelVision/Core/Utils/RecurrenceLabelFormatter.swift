import Foundation

enum RecurrenceLabelFormatter {
    /// Returns a human-friendly frequency label.
    /// - Parameters:
    ///   - days: Set of ISO weekdays (1=Mon … 7=Sun)
    ///   - placeholder: What to show when days is empty. Default "" to suppress flicker.
    /// - Examples:
    ///   - [] -> "" (or placeholder)
    ///   - 7 days -> "Daily"
    ///   - Weekdays -> "Weekdays"
    ///   - Weekends -> "Weekends"
    ///   - Single day -> "Every Tue"
    ///   - Up to 3 days -> "Every Tue, Thu, Sun"
    ///   - 4–6 days -> "4x/week"
    static func label(for days: Set<Int>, placeholder: String = "") -> String {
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
