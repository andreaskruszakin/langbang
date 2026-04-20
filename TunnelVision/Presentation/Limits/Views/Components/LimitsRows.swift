import SwiftUI
import FamilyControls
import ManagedSettings

enum LimitsRowStyle: Equatable {
    case standalone
    case grouped
}

// MARK: - Daily Limit Row

struct DailyLimitRow: View {
    let limit: DailyLimit
    var style: LimitsRowStyle = .standalone
    var onTap: (() -> Void)?
    var onDelete: (() -> Void)?

    private var displayTokens: [DisplayToken] {
        let applications = FamilyActivityUtils
            .decodeAppTokens(from: limit.appTokens.removingDuplicatesPreservingOrder())
            .map(DisplayToken.application)
        let categories = FamilyActivityUtils
            .decodeCategoryTokens(from: limit.categoryTokens.removingDuplicatesPreservingOrder())
            .map(DisplayToken.category)
        let webDomains = FamilyActivityUtils
            .decodeWebDomainTokens(from: limit.webDomainTokens.removingDuplicatesPreservingOrder())
            .map(DisplayToken.webDomain)
        return (applications + categories + webDomains).removingDuplicatesPreservingOrder()
    }

    private var displayedIconCount: Int {
        min(3, displayTokens.count)
    }

    private var displayedTokens: [DisplayToken] {
        Array(displayTokens.prefix(3))
    }

    var body: some View {
        Group {
            if style == .standalone {
                rowContent
                    .padding(.vertical, RowTokens.verticalPadding)
                    .padding(.horizontal, RowTokens.horizontalPadding)
                    .background(RowTokens.background)
            } else {
                rowContent
                    .padding(.vertical, 14)
            }
        }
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
        .contentShape(Rectangle())
        .onTapGesture {
            onTap?()
        }
    }

    private var rowContent: some View {
        HStack(spacing: 12) {
            appIcon

            appTitle

            Spacer()

            Text(limit.minutesPerDay == 0 ? "Always blocked" : "\(limit.minutesPerDay) min/day")
                .font(DSTypography.bodySmall)
                .foregroundStyle(limit.minutesPerDay == 0 ? DSColors.error.opacity(0.8) : DSColors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Shows the actual app name via FamilyControls Label when there's exactly one token,
    /// otherwise falls back to the stored "2 apps" / "3 apps" string.
    @ViewBuilder
    private var appTitle: some View {
        if displayTokens.count == 1 {
            switch displayTokens[0] {
            case .application(let token):
                Label(token)
                    .labelStyle(.titleOnly)
                    .font(DSTypography.body)
                    .foregroundStyle(DSColors.textPrimary)
                    .lineLimit(1)
            case .category(let token):
                Label(token)
                    .labelStyle(.titleOnly)
                    .font(DSTypography.body)
                    .foregroundStyle(DSColors.textPrimary)
                    .lineLimit(1)
            case .webDomain(let token):
                Label(token)
                    .labelStyle(.titleOnly)
                    .font(DSTypography.body)
                    .foregroundStyle(DSColors.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        } else {
            Text(limit.appName)
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textPrimary)
        }
    }

    private var appIcon: some View {
        HStack(spacing: displayedIconCount > 1 ? -10 : 0) {
            if displayedIconCount == 0 {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.gray.opacity(0.3))
                    .frame(width: 32, height: 32)
                    .overlay {
                        Image(systemName: "app.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(DSColors.textSecondary)
                    }
            } else {
                ForEach(Array(displayedTokens.enumerated()), id: \.element) { index, token in
                    tokenThumbnail(token)
                        .zIndex(Double(displayedIconCount - index))
                }
            }
        }
        .frame(width: displayedIconCount > 1 ? 28 + CGFloat(displayedIconCount - 1) * 18 : 28, alignment: .leading)
    }
}

// MARK: - Focus Schedule Row

struct FocusScheduleRow: View {
    let schedule: FocusSchedule
    var style: LimitsRowStyle = .standalone
    var onTap: (() -> Void)?
    var onDelete: (() -> Void)?

    private var displayTokens: [DisplayToken] {
        let applications = FamilyActivityUtils
            .decodeAppTokens(
                from: schedule.blockedApps
                    .flatMap(\.appTokens)
                    .removingDuplicatesPreservingOrder()
            )
            .map(DisplayToken.application)
        let categories = FamilyActivityUtils
            .decodeCategoryTokens(
                from: schedule.blockedApps
                    .flatMap(\.categoryTokens)
                    .removingDuplicatesPreservingOrder()
            )
            .map(DisplayToken.category)
        let webDomains = FamilyActivityUtils
            .decodeWebDomainTokens(
                from: schedule.blockedApps
                    .flatMap(\.webDomainTokens)
                    .removingDuplicatesPreservingOrder()
            )
            .map(DisplayToken.webDomain)
        return (applications + categories + webDomains).removingDuplicatesPreservingOrder()
    }

    private var displayedIconCount: Int {
        min(3, displayTokens.count)
    }

    private var displayedTokens: [DisplayToken] {
        Array(displayTokens.prefix(3))
    }

    var body: some View {
        Group {
            if style == .standalone {
                rowContent
                    .padding(CardTokens.padding)
                    .glassCard(style: .interactive)
            } else {
                rowContent
                    .padding(.vertical, 14)
            }
        }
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
        .contentShape(Rectangle())
        .onTapGesture {
            onTap?()
        }
    }

    private var rowContent: some View {
        HStack(spacing: 12) {
            Image(systemName: focusSymbolName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(DSColors.textSecondary)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(schedule.name)
                    .font(DSTypography.body)
                    .foregroundStyle(DSColors.textPrimary)

                Text(timeRangeText)
                    .font(DSTypography.caption)
                    .foregroundStyle(DSColors.textSecondary)
            }

            Spacer(minLength: 8)

            appIconStack

            if schedule.isActive {
                Circle()
                    .fill(DSColors.success)
                    .frame(width: 8, height: 8)
            }

            if style == .standalone {
                Image(systemName: "chevron.right")
                    .font(.system(size: RowTokens.accessoryIconSize, weight: .semibold))
                    .foregroundStyle(DSColors.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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

    private var focusSymbolName: String {
        let normalized = schedule.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if normalized.contains("deep work") || normalized.contains("work") || normalized.contains("productiv") {
            return "briefcase.fill"
        }
        if normalized.contains("wind down") || normalized.contains("sleep") || normalized.contains("night") {
            return "moon.stars.fill"
        }
        if normalized.contains("morning") || normalized.contains("sunrise") {
            return "sunrise.fill"
        }
        if normalized.contains("social") {
            return "bubble.left.and.bubble.right.fill"
        }
        if normalized.contains("game") {
            return "gamecontroller.fill"
        }
        if normalized.contains("news") {
            return "newspaper.fill"
        }
        if normalized.contains("entertain") {
            return "tv.fill"
        }

        return "lock.fill"
    }

    private var appIconStack: some View {
        HStack(spacing: displayedIconCount > 1 ? -10 : 0) {
            if displayedIconCount == 0 {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.gray.opacity(0.3))
                    .frame(width: 28, height: 28)
                    .overlay {
                        Image(systemName: "app.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(DSColors.textSecondary)
                    }
            } else {
                ForEach(Array(displayedTokens.enumerated()), id: \.element) { index, token in
                    tokenThumbnail(token)
                        .zIndex(Double(displayedIconCount - index))
                }
            }
        }
        .frame(width: displayedIconCount > 1 ? 28 + CGFloat(displayedIconCount - 1) * 18 : 28, alignment: .leading)
    }
}

private extension Array where Element: Hashable {
    func removingDuplicatesPreservingOrder() -> [Element] {
        var seen = Set<Element>()
        var result: [Element] = []
        result.reserveCapacity(count)

        for element in self where seen.insert(element).inserted {
            result.append(element)
        }

        return result
    }
}

private enum DisplayToken: Hashable {
    case application(ApplicationToken)
    case category(ActivityCategoryToken)
    case webDomain(WebDomainToken)
}

@ViewBuilder
private func tokenThumbnail(_ token: DisplayToken) -> some View {
    switch token {
    case .application(let applicationToken):
        Label(applicationToken)
            .labelStyle(.iconOnly)
            .frame(width: 28, height: 28)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    case .category(let categoryToken):
        Label(categoryToken)
            .labelStyle(.iconOnly)
            .frame(width: 28, height: 28)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    case .webDomain:
        // WebDomainToken's Label icon is tiny and inconsistent; use our own Safari glyph
        // on a white rounded background to match Apple's own website-limit thumbnail.
        Image(systemName: "safari.fill")
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

// MARK: - Blocked App Row

struct BlockedAppRow: View {
    let app: BlockedAppInfo
    var style: LimitsRowStyle = .standalone
    var onTap: (() -> Void)?
    var onDelete: (() -> Void)?

    var body: some View {
        Group {
            if style == .standalone {
                rowContent
                    .padding(.vertical, RowTokens.verticalPadding)
                    .padding(.horizontal, RowTokens.horizontalPadding)
                    .background(RowTokens.background)
            } else {
                rowContent
                    .padding(.vertical, 14)
            }
        }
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
        .contentShape(Rectangle())
        .onTapGesture {
            onTap?()
        }
    }

    private var rowContent: some View {
        HStack(spacing: 12) {
            appIcon

            appTitle

            Spacer()

            Text(activeDaysText)
                .font(DSTypography.bodySmall)
                .foregroundStyle(DSColors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var appIcon: some View {
        if let token = applicationToken {
            Label(token)
                .labelStyle(.iconOnly)
                .frame(width: 32, height: 32)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        } else if let token = categoryToken {
            Label(token)
                .labelStyle(.iconOnly)
                .frame(width: 32, height: 32)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        } else {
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

    @ViewBuilder
    private var appTitle: some View {
        if let token = applicationToken {
            Label(token)
                .labelStyle(.titleOnly)
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textPrimary)
                .lineLimit(1)
        } else if let token = categoryToken {
            Label(token)
                .labelStyle(.titleOnly)
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textPrimary)
                .lineLimit(1)
        } else {
            Text(app.appName)
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textPrimary)
        }
    }

    private var applicationToken: ApplicationToken? {
        FamilyActivityUtils.decodeAppTokens(from: app.appTokens).first
    }

    private var categoryToken: ActivityCategoryToken? {
        FamilyActivityUtils.decodeCategoryTokens(from: app.categoryTokens).first
    }

    private var activeDaysText: String {
        if app.activeDays == Set(Weekday.allCases) {
            return "Always blocked"
        }

        return app.activeDays
            .sorted { $0.rawValue < $1.rawValue }
            .map(\.shortLabel)
            .joined(separator: ", ")
    }
}

private struct BlockedAppThumbnail: View {
    let app: BlockedAppInfo

    private var applicationToken: ApplicationToken? {
        FamilyActivityUtils.decodeAppTokens(from: app.appTokens).first
    }

    private var categoryToken: ActivityCategoryToken? {
        FamilyActivityUtils.decodeCategoryTokens(from: app.categoryTokens).first
    }

    var body: some View {
        Group {
            if let token = applicationToken {
                Label(token)
                    .labelStyle(.iconOnly)
            } else if let token = categoryToken {
                Label(token)
                    .labelStyle(.iconOnly)
            } else {
                Image(systemName: "app.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(DSColors.textSecondary)
            }
        }
        .frame(width: 24, height: 24)
        .background(Color.gray.opacity((applicationToken == nil && categoryToken == nil) ? 0.3 : 0), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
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
