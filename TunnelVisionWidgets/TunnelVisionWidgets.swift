import WidgetKit
import SwiftUI
import AppIntents

struct HabitWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: HabitWidgetSnapshot
}

struct HabitWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> HabitWidgetEntry {
        HabitWidgetEntry(date: Date(), snapshot: HabitWidgetSnapshot.placeholder())
    }

    func getSnapshot(in context: Context, completion: @escaping (HabitWidgetEntry) -> Void) {
        let snapshot = HabitWidgetStorage.loadSnapshot() ?? HabitWidgetSnapshot.placeholder()
        completion(HabitWidgetEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HabitWidgetEntry>) -> Void) {
        let snapshot = HabitWidgetStorage.loadSnapshot() ?? HabitWidgetSnapshot.placeholder()
        let entry = HabitWidgetEntry(date: Date(), snapshot: snapshot)
        let nextRefresh = Calendar.current.nextDate(
            after: Date(),
            matching: DateComponents(hour: 0, minute: 0),
            matchingPolicy: .nextTime
        ) ?? Date().addingTimeInterval(4 * 60 * 60)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct TunnelVisionWidgets: Widget {
    private let kind: String = HabitWidgetConstants.kind
    private let widgetBackground = Color(red: 18/255, green: 18/255, blue: 18/255)

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HabitWidgetProvider()) { entry in
            HabitWidgetView(entry: entry)
                .containerBackground(widgetBackground, for: .widget)
        }
        .configurationDisplayName("Today")
        .description("Your habits for today.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

private struct HabitWidgetView: View {
    let entry: HabitWidgetEntry
    @Environment(\.widgetFamily) private var family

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
                .widgetURL(URL(string: "tunnelvision://"))
            }
        }
        .widgetURL(URL(string: "tunnelvision://habit"))
    }

    private var largeLayout: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if entry.snapshot.items.isEmpty {
                emptyState
            } else {
                ForEach(entry.snapshot.items.prefix(6)) { item in
                    habitRow(item: item)
                }
            }
            Spacer(minLength: 0)
        }
        .widgetURL(URL(string: "tunnelvision://habit"))
    }

    private var mediumLayout: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if entry.snapshot.items.isEmpty {
                emptyState
            } else {
                ForEach(entry.snapshot.items.prefix(4)) { item in
                    habitRow(item: item)
                }
            }
            Spacer(minLength: 0)
        }
        .widgetURL(URL(string: "tunnelvision://habit"))
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Today")
                .font(.headline)
            Spacer()
            Text("\(entry.snapshot.completedCount)/\(entry.snapshot.totalCount)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var emptyState: some View {
        Text("No habits yet")
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func habitRow(item: HabitWidgetItem) -> some View {
        HStack(spacing: 8) {
            Text(item.emoji)
                .font(.system(size: 16))
                .frame(width: 22)
            Text(item.name)
                .font(.subheadline)
                .lineLimit(1)
            Spacer(minLength: 8)
            if item.isCompleted {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Button(intent: CompleteHabitIntent(habitId: item.id, dayKey: entry.snapshot.dayKey)) {
                    Image(systemName: "circle")
                }
                .buttonStyle(.plain)
            }
        }
        .opacity(item.state == .upcoming ? 0.7 : 1)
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

#if DEBUG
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
#endif
