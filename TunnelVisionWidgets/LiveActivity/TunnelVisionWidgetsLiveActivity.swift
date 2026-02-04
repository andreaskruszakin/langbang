import ActivityKit
import WidgetKit
import SwiftUI

struct TunnelVisionWidgetsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: HabitLiveActivityAttributes.self) { context in
            lockScreenView(context)
                .activityBackgroundTint(.black.opacity(0.2))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    EmptyView()
                        .frame(width: 0, height: 0)
                }
            } compactLeading: {
                Text(context.attributes.emoji)
                    .font(.system(size: 14))
            } compactTrailing: {
                compactCountdownText(start: context.state.startDate, end: context.state.endDate)
            } minimal: {
                Text(context.attributes.emoji)
                    .font(.system(size: 16))
            }
            .widgetURL(URL(string: "tunnelvision://habit/\(context.attributes.habitId.uuidString)"))
        }
    }

    private func lockScreenView(_ context: ActivityViewContext<HabitLiveActivityAttributes>) -> some View {
        HStack(spacing: 12) {
            Text(context.attributes.emoji)
                .font(.system(size: 28))
            VStack(alignment: .leading, spacing: 4) {
                Text(context.attributes.habitName)
                    .font(.system(size: 16, weight: .semibold))
                countdownText(start: context.state.startDate, end: context.state.endDate)
                    .font(.system(size: 14, weight: .medium))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private func countdownText(start: Date, end: Date) -> some View {
        if end > start {
            Text(timerInterval: start...end, countsDown: true)
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: true))
                .foregroundStyle(.white)
        } else {
            Text("00:00")
                .monospacedDigit()
                .foregroundStyle(.white)
        }
    }

    @ViewBuilder
    private func compactCountdownText(start: Date, end: Date) -> some View {
        if end > start {
            Text(timerInterval: start...end, countsDown: true)
                .monospacedDigit()
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .allowsTightening(true)
                .contentTransition(.numericText(countsDown: true))
                .foregroundStyle(.white)
                .frame(width: 46, alignment: .trailing)
        } else {
            Text("00:00")
                .monospacedDigit()
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 46, alignment: .trailing)
        }
    }
}

extension HabitLiveActivityAttributes {
    fileprivate static var preview: HabitLiveActivityAttributes {
        HabitLiveActivityAttributes(
            habitId: UUID(),
            habitName: "Focus",
            emoji: "⚡️",
            kind: .timer
        )
    }
}

extension HabitLiveActivityAttributes.ContentState {
    fileprivate static var preview: HabitLiveActivityAttributes.ContentState {
        let start = Date()
        let end = start.addingTimeInterval(30 * 60)
        return HabitLiveActivityAttributes.ContentState(startDate: start, endDate: end, isPaused: false)
    }
}

#Preview("Notification", as: .content, using: HabitLiveActivityAttributes.preview) {
    TunnelVisionWidgetsLiveActivity()
} contentStates: {
    HabitLiveActivityAttributes.ContentState.preview
}

#Preview("Dynamic Island · Compact", as: .dynamicIsland(.compact), using: HabitLiveActivityAttributes.preview) {
    TunnelVisionWidgetsLiveActivity()
} contentStates: {
    HabitLiveActivityAttributes.ContentState.preview
}

#Preview("Dynamic Island · Minimal", as: .dynamicIsland(.minimal), using: HabitLiveActivityAttributes.preview) {
    TunnelVisionWidgetsLiveActivity()
} contentStates: {
    HabitLiveActivityAttributes.ContentState.preview
}
