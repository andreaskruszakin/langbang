import SwiftUI

// MARK: - Preview Views

/// Preview showing empty state for new users.
struct HabitsPreviewEmpty: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DayCalendarView(
                    selectedDate: .constant(Date.now),
                    progressStore: DayProgressStore()
                )
                HabitsEmptyView { }
            }
        }
        .navigationTitle("Today")
        .toolbarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: {}) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold))
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: {}) {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 14, weight: .semibold))
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: {}) {
                    Image(systemName: "plus").fontWeight(.semibold)
                }
            }
        }
    }
}

/// Preview showing populated state with sample habits.
struct HabitsPreviewPopulated: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DayCalendarView(
                    selectedDate: .constant(Date.now),
                    progressStore: DayProgressStore()
                )
                HabitsListSection(
                    items: PreviewHabitData.listItems,
                    displayProvider: { item in
                        HabitsViewModel.HabitListRowDisplay(
                            subtitleText: HabitRowDetailsFormatter.listSubtitleText(
                                item: item,
                                showRecurrenceLabel: true,
                                dayKey: Date.now.tv_dayKey(),
                                wasResetToday: false
                            ),
                            titleColor: (item.completed || item.skipped) ? .gray : .white,
                            isStrikethrough: item.completed || item.skipped,
                            emojiOpacity: item.completed ? 0.7 : 1.0,
                            visionGlowHex: nil
                        )
                    },
                    onOpenDetail: { _ in },
                    contextMenu: { _ in HabitContextMenu(onEdit: {}, onDelete: {}) }
                )
                
                Button(action: {}) {
                    HStack(spacing: 10) {
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.gray)
                        Text("New Habit")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(.gray)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .glassCard(
                        cornerRadius: 999,
                        style: .interactive
                    )
                }
                .buttonStyle(.plain)
                .padding(.top, 24)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Today")
        .toolbarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: {}) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold))
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: {}) {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 14, weight: .semibold))
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: {}) {
                    Image(systemName: "plus").fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: - Sample Data

/// Sample habit data for SwiftUI previews.
enum PreviewHabitData {
    
    static let nowItems: [HabitInstance] = [
        HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Morning Meditation",
            emoji: "\u{1F9D8}",
            type: .timer,
            startAt: Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date.now),
            endAt: Calendar.current.date(bySettingHour: 7, minute: 15, second: 0, of: Date.now),
            progress: .time(total: 900, remaining: 300),
            completed: false,
            friends: [],
            hasBeenStarted: true,
            recurrenceDays: Set(1...7)
        ),
        HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Drink Water",
            emoji: "\u{1F4A7}",
            type: .track,
            startAt: nil,
            endAt: nil,
            progress: .reps(done: 4, total: 8),
            completed: false,
            friends: [],
            hasBeenStarted: false,
            recurrenceDays: Set(1...7),
            trackGoalUnit: HabitUnit.times.rawValue
        )
    ]
    
    static let upcomingItems: [HabitInstance] = [
        HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Deep Work Session",
            emoji: "\u{1F4BB}",
            type: .schedule,
            startAt: Calendar.current.date(bySettingHour: 14, minute: 0, second: 0, of: Date.now),
            endAt: Calendar.current.date(bySettingHour: 16, minute: 0, second: 0, of: Date.now),
            progress: .time(total: 7200, remaining: 7200),
            completed: false,
            friends: [],
            hasBeenStarted: false,
            recurrenceDays: [1, 2, 3, 4, 5]
        ),
        HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Evening Workout",
            emoji: "\u{1F3CB}\u{FE0F}",
            type: .timer,
            startAt: Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: Date.now),
            endAt: Calendar.current.date(bySettingHour: 19, minute: 0, second: 0, of: Date.now),
            progress: .time(total: 3600, remaining: 3600),
            completed: false,
            friends: [],
            hasBeenStarted: false,
            recurrenceDays: [1, 3, 5]
        )
    ]
    
    static let completedItems: [HabitInstance] = [
        HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Morning Stretch",
            emoji: "\u{1F305}",
            type: .schedule,
            startAt: Calendar.current.date(bySettingHour: 6, minute: 30, second: 0, of: Date.now),
            endAt: Calendar.current.date(bySettingHour: 6, minute: 45, second: 0, of: Date.now),
            progress: .time(total: 900, remaining: 0),
            completed: true,
            friends: [],
            hasBeenStarted: true,
            recurrenceDays: Set(1...7)
        ),
        HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Read 20 pages",
            emoji: "\u{1F4DA}",
            type: .track,
            startAt: nil,
            endAt: nil,
            progress: .reps(done: 20, total: 20),
            completed: true,
            friends: [],
            hasBeenStarted: false,
            recurrenceDays: Set(1...7),
            trackGoalUnit: HabitUnit.times.rawValue
        )
    ]

    static var listItems: [HabitInstance] {
        nowItems + upcomingItems + completedItems
    }
}

// MARK: - Preview Providers

#Preview("Empty State") {
    NavigationStack { HabitsPreviewEmpty() }
        .preferredColorScheme(.dark)
}

#Preview("With Habits") {
    NavigationStack { HabitsPreviewPopulated() }
        .preferredColorScheme(.dark)
}
