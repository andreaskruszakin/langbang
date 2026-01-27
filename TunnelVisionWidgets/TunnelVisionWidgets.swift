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

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HabitWidgetProvider()) { entry in
            HabitWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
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
        VStack(alignment: .leading, spacing: 8) {
            header
            if entry.snapshot.items.isEmpty {
                emptyState
            } else {
                ForEach(entry.snapshot.items.prefix(2)) { item in
                    habitRow(item: item)
                }
            }
            Spacer(minLength: 0)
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
