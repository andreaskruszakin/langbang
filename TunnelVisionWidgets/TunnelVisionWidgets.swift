import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Timeline Entry

struct HabitWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: HabitWidgetSnapshot
}

// MARK: - Timeline Provider

struct HabitWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> HabitWidgetEntry {
        HabitWidgetEntry(date: Date(), snapshot: HabitWidgetSnapshot.placeholder())
    }

    func getSnapshot(in context: Context, completion: @escaping (HabitWidgetEntry) -> Void) {
        let now = Date()
        let snapshot = HabitWidgetStorage.loadSnapshot() ?? HabitWidgetSnapshot.placeholder()
        completion(HabitWidgetEntry(date: now, snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HabitWidgetEntry>) -> Void) {
        let now = Date()
        let todayKey = widgetDayKey(for: now)
        let snapshot = HabitWidgetStorage.loadSnapshot() ?? HabitWidgetSnapshot.placeholder()
        let entry = HabitWidgetEntry(date: now, snapshot: snapshot)
        let isStale = snapshot.dayKey != todayKey
        let hasActiveTimer = !isStale && snapshot.items.contains { $0.timerIsRunning }
        let refreshInterval: TimeInterval = hasActiveTimer ? 15 * 60 : 60 * 60
        let nextRefresh = now.addingTimeInterval(refreshInterval)
        let midnight = nextMidnight(after: now)
        let refreshDate = min(nextRefresh, midnight)
        completion(Timeline(entries: [entry], policy: .after(refreshDate)))
    }
}

private func widgetDayKey(for date: Date) -> String {
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = .autoupdatingCurrent
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter.string(from: date)
}

private func nextMidnight(after date: Date) -> Date {
    let calendar = Calendar.autoupdatingCurrent
    let startOfDay = calendar.startOfDay(for: date)
    return calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? date.addingTimeInterval(24 * 60 * 60)
}

// MARK: - Widget Configuration

struct TunnelVisionWidgets: Widget {
    private let kind: String = HabitWidgetConstants.kind
    private let widgetBackground = Color(red: 18/255, green: 18/255, blue: 18/255)

    var body: some WidgetConfiguration {
        let base = StaticConfiguration(kind: kind, provider: HabitWidgetProvider()) { entry in
            HabitWidgetView(entry: entry)
                .containerBackground(widgetBackground, for: .widget)
        }
        .configurationDisplayName("Daily Habits")
        .description("Stay on track with today’s plan.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
        if #available(iOS 26.0, *) {
            return base.pushHandler(TunnelVisionWidgetPushHandler.self)
        } else {
            return base
        }
    }
}

// MARK: - Widget View

private struct HabitWidgetView: View {
    let entry: HabitWidgetEntry
    @Environment(\.widgetFamily) private var family
    private var isPremium: Bool {
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" {
            return true
        }
        return HabitWidgetStorage.loadIsPremium()
    }

    var body: some View {
        switch family {
        case .systemSmall:
            smallLayout
        case .systemMedium:
            mediumLayout
        case .systemLarge:
            largeLayout
        default:
            smallLayout
        }
    }

    private var smallLayout: some View {
        Group {
            if let firstItem = entry.snapshot.items.first(where: { $0.isCompletable }) {
                SmallHabitFocusedWidgetView(
                    item: firstItem,
                    dayKey: entry.snapshot.dayKey
                )
            } else {
                VStack(spacing: 8) {
                    Spacer(minLength: 0)
                    Text("👋")
                        .font(.system(size: 28))
                    Text("No habits left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("Tap here to add more habits")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Spacer(minLength: 0)
                }
            }
        }
        .widgetURL(URL(string: smallWidgetURL))
    }

    private var smallWidgetURL: String {
        if let firstItem = entry.snapshot.items.first(where: { $0.isCompletable }) {
            return "tunnelvision://habit/\(firstItem.id)"
        }
        return "tunnelvision://habits"
    }

    private var largeLayout: some View {
        Group {
            if isPremium {
                LargeHabitWidgetView(entry: entry)
            } else {
                PremiumLockedWidgetView(size: .systemLarge)
            }
        }
        .widgetURL(URL(string: isPremium ? "tunnelvision://habits" : "tunnelvision://paywall"))
    }

    private var mediumLayout: some View {
        Group {
            if isPremium {
                MediumHabitWidgetView(entry: entry)
            } else {
                PremiumLockedWidgetView(size: .systemMedium)
            }
        }
        .widgetURL(URL(string: isPremium ? "tunnelvision://habits" : "tunnelvision://paywall"))
    }
}

#Preview(as: .systemSmall) {
    TunnelVisionWidgets()
} timeline: {
    HabitWidgetEntry(date: Date(), snapshot: HabitWidgetSnapshot.placeholder())
}

#Preview(as: .systemLarge) {
    TunnelVisionWidgets()
} timeline: {
    HabitWidgetEntry(date: Date(), snapshot: HabitWidgetSnapshot.placeholder())
}

#Preview(as: .systemMedium) {
    TunnelVisionWidgets()
} timeline: {
    HabitWidgetEntry(date: Date(), snapshot: HabitWidgetSnapshot.placeholder())
}

#Preview("Small · Timer", as: .systemSmall) {
    TunnelVisionWidgets()
} timeline: {
    HabitWidgetEntry(date: Date(), snapshot: .previewSingle(.previewTimer))
}

#Preview("Small · Track", as: .systemSmall) {
    TunnelVisionWidgets()
} timeline: {
    HabitWidgetEntry(date: Date(), snapshot: .previewSingle(.previewTrackComplete))
}

#Preview("Small · Schedule", as: .systemSmall) {
    TunnelVisionWidgets()
} timeline: {
    HabitWidgetEntry(date: Date(), snapshot: .previewSingle(.previewSchedule))
}

private extension HabitWidgetSnapshot {
    static func previewSingle(_ item: HabitWidgetItem) -> HabitWidgetSnapshot {
        HabitWidgetSnapshot(
            generatedAt: Date(),
            dayKey: "2026-01-27",
            totalCount: 1,
            completedCount: item.isCompleted ? 1 : 0,
            items: [item]
        )
    }
}

private extension HabitWidgetItem {
    static var previewTimer: HabitWidgetItem {
        HabitWidgetItem(
            id: UUID().uuidString,
            name: "Hydrate",
            emoji: "💧",
            progress: 0.5,
            isCompleted: false,
            state: .now,
            stats: HabitWidgetStats(timeText: "30m", points: 62),
            isCompletable: true
        )
    }

    static var previewTrackComplete: HabitWidgetItem {
        HabitWidgetItem(
            id: UUID().uuidString,
            name: "Workout",
            emoji: "🏋️",
            progress: 1.0,
            isCompleted: true,
            state: .completed,
            stats: HabitWidgetStats(timeText: "3/3 times", points: 24),
            isCompletable: true
        )
    }

    static var previewSchedule: HabitWidgetItem {
        HabitWidgetItem(
            id: UUID().uuidString,
            name: "Sleep",
            emoji: "🌙",
            progress: 0.0,
            isCompleted: false,
            state: .upcoming,
            stats: HabitWidgetStats(timeText: "21:30 – 06:00", points: 0),
            isCompletable: false
        )
    }
}
