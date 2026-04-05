import SwiftUI

// MARK: - Daily Limit Row

struct DailyLimitRow: View {
    let limit: DailyLimit
    var onDelete: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            appIcon

            Text(limit.appName)
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textPrimary)

            Spacer()

            Text("\(limit.minutesPerDay) min/day")
                .font(DSTypography.bodySmall)
                .foregroundStyle(DSColors.textSecondary)
        }
        .padding(.vertical, RowTokens.verticalPadding)
        .padding(.horizontal, RowTokens.horizontalPadding)
        .background(RowTokens.background)
        .contextMenu {
            if let onDelete {
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("Delete Limit", systemImage: "trash")
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(limit.appName), \(limit.minutesPerDay) minutes per day")
    }

    private var appIcon: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(Color.gray.opacity(0.3))
            .frame(width: 32, height: 32)
            .overlay {
                Image(systemName: "app.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(DSColors.textSecondary)
            }
    }
}

// MARK: - Focus Schedule Row

struct FocusScheduleRow: View {
    let schedule: FocusSchedule
    var onDelete: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            Text(schedule.emoji.isEmpty ? "\u{1F512}" : schedule.emoji)
                .font(.title2)

            VStack(alignment: .leading, spacing: 2) {
                Text(schedule.name)
                    .font(DSTypography.body)
                    .foregroundStyle(DSColors.textPrimary)

                Text(timeRangeText)
                    .font(DSTypography.caption)
                    .foregroundStyle(DSColors.textSecondary)
            }

            Spacer(minLength: 8)

            HStack(spacing: -6) {
                ForEach(schedule.blockedApps.prefix(3)) { app in
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 24, height: 24)
                        .overlay {
                            Image(systemName: "app.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(DSColors.textSecondary)
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(Color.black, lineWidth: 1)
                        }
                }
            }

            if schedule.isActive {
                Circle()
                    .fill(DSColors.success)
                    .frame(width: 8, height: 8)
            }

            Image(systemName: "chevron.right")
                .font(.system(size: RowTokens.accessoryIconSize, weight: .semibold))
                .foregroundStyle(DSColors.textSecondary)
        }
        .padding(CardTokens.padding)
        .glassCard(style: .interactive)
        .contextMenu {
            if let onDelete {
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("Delete Schedule", systemImage: "trash")
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(schedule.name), \(timeRangeText)")
    }

    private var timeRangeText: String {
        let start = formatTime(schedule.startTime)
        let end = formatTime(schedule.endTime)
        return "\(start) - \(end)"
    }

    private func formatTime(_ components: DateComponents) -> String {
        let hour = components.hour ?? 0
        let minute = components.minute ?? 0
        return String(format: "%02d:%02d", hour, minute)
    }
}

// MARK: - Blocked App Row

struct BlockedAppRow: View {
    let app: BlockedAppInfo
    var onDelete: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            appIcon

            Text(app.appName)
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textPrimary)

            Spacer()

            Text("Always blocked")
                .font(DSTypography.bodySmall)
                .foregroundStyle(DSColors.textSecondary)
        }
        .padding(.vertical, RowTokens.verticalPadding)
        .padding(.horizontal, RowTokens.horizontalPadding)
        .background(RowTokens.background)
        .contextMenu {
            if let onDelete {
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("Remove App", systemImage: "trash")
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(app.appName), always blocked")
    }

    private var appIcon: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(Color.gray.opacity(0.3))
            .frame(width: 32, height: 32)
            .overlay {
                Image(systemName: "app.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(DSColors.textSecondary)
            }
    }
}

// MARK: - Previews

#Preview("Limits Rows") {
    let vm = LimitsViewModel.preview()
    VStack(spacing: 16) {
        VStack(spacing: 1) {
            ForEach(vm.dailyLimits) { limit in
                DailyLimitRow(limit: limit, onDelete: {})
            }
        }
        .clipShape(.rect(cornerRadius: CardTokens.cornerRadius))

        ForEach(vm.focusSchedules) { schedule in
            FocusScheduleRow(schedule: schedule, onDelete: {})
        }

        VStack(spacing: 1) {
            ForEach(vm.alwaysBlockedApps) { app in
                BlockedAppRow(app: app, onDelete: {})
            }
        }
        .clipShape(.rect(cornerRadius: CardTokens.cornerRadius))
    }
    .padding()
    .appBackground()
    .preferredColorScheme(.dark)
}
