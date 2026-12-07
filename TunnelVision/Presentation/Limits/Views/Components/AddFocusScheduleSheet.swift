import SwiftUI
import FamilyControls
import ManagedSettings

private struct FocusScheduleCategory: Equatable {
    let name: String
    let symbol: String

    static let work = FocusScheduleCategory(name: "Work", symbol: "briefcase.fill")
    static let study = FocusScheduleCategory(name: "Study", symbol: "book.fill")
    static let nighttime = FocusScheduleCategory(name: "Nighttime", symbol: "moon.stars.fill")
    static let socialMedia = FocusScheduleCategory(name: "Social Media", symbol: "bubble.left.fill")
    static let deepFocus = FocusScheduleCategory(name: "Deep Focus", symbol: "brain.head.profile")
    static let wellness = FocusScheduleCategory(name: "Wellness", symbol: "heart.fill")

    static let all: [FocusScheduleCategory] = [
        .work,
        .study,
        .nighttime,
        .socialMedia,
        .deepFocus,
        .wellness,
    ]

    static func from(name: String) -> FocusScheduleCategory {
        all.first { $0.name == name } ?? .socialMedia
    }
}

struct AddFocusScheduleSheet: View {
    let viewModel: LimitsViewModel
    let factory: PresentationDependencyFactory
    let existingSchedule: FocusSchedule?
    let initialCategoryName: String?
    @Environment(\.dismiss) private var dismiss

    // MARK: - State

    @State private var scheduleName: String = "Social Media"          // selected category name
    @State private var appSelection = FamilyActivitySelection()       // apps + categories to block
    @State private var showAppPicker = false                          // FamilyActivityPicker presentation
    @State private var startTime = Calendar.current.date(from: DateComponents(hour: 9, minute: 0)) ?? .now  // "from" time
    @State private var endTime = Calendar.current.date(from: DateComponents(hour: 17, minute: 0)) ?? .now  // "to" time
    @State private var activeDays: Set<Weekday> = Set(Weekday.allCases)  // weekday repeat
    @State private var contentHeight: CGFloat = 400                   // sheet height driver
    @State private var showAuthDeniedAlert = false
    @State private var isCheckingAuth = false
    @State private var currentDate: Date = .now                       // ticks every 30s so "actively blocked" state stays fresh
    @State private var showRemovalConfirmation = false                 // presents "Pause / Delete permanently" sheet

    private var selectedAppCount: Int {
        appSelection.applicationTokens.count
            + appSelection.categoryTokens.count
            + appSelection.webDomainTokens.count    // include websites in the count so the save button enables
    }

    private var selectedApplicationTokens: [ApplicationToken] {
        Array(appSelection.applicationTokens)
    }

    private var selectedCategoryTokens: [ActivityCategoryToken] {
        Array(appSelection.categoryTokens)
    }

    private var selectedCategory: FocusScheduleCategory {
        FocusScheduleCategory.from(name: scheduleName)
    }

    // MARK: - Active Block Detection

    /// True when the existing schedule is currently inside its block window — edits must be blocked.
    private var isCurrentlyBlocking: Bool {
        guard let schedule = existingSchedule else { return false }
        return Self.isScheduleCurrentlyBlocking(schedule, at: currentDate)
    }

    /// Formatted "HH:mm" end-of-block time used in the disabled delete notice.
    private var activeBlockEndTimeLabel: String? {
        guard let schedule = existingSchedule, isCurrentlyBlocking,
              let end = Self.blockEndDate(for: schedule, at: currentDate) else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: end)
    }

    /// iOS Calendar weekday (1=Sun…7=Sat) → app Weekday rawValue (1=Mon…7=Sun).
    private static let iosToAppWeekday: [Int: Int] = [1: 7, 2: 1, 3: 2, 4: 3, 5: 4, 6: 5, 7: 6]

    private static func isScheduleCurrentlyBlocking(_ schedule: FocusSchedule, at now: Date) -> Bool {
        guard schedule.isActive else { return false }                 // user toggled the schedule off
        let calendar = Calendar.current
        let comps = calendar.dateComponents([.hour, .minute, .weekday], from: now)
        guard let hour = comps.hour, let minute = comps.minute, let iosWeekday = comps.weekday,
              let startHour = schedule.startTime.hour, let startMinute = schedule.startTime.minute,
              let endHour = schedule.endTime.hour, let endMinute = schedule.endTime.minute else { return false }

        let appWeekday = iosToAppWeekday[iosWeekday] ?? iosWeekday
        guard schedule.activeDays.map(\.rawValue).contains(appWeekday) else { return false }

        let currentMinutes = hour * 60 + minute
        let startMinutes = startHour * 60 + startMinute
        let endMinutes = endHour * 60 + endMinute
        if endMinutes <= startMinutes {                               // overnight wrap (e.g. 22:00 → 06:00)
            return currentMinutes >= startMinutes || currentMinutes < endMinutes
        }
        return currentMinutes >= startMinutes && currentMinutes < endMinutes
    }

    private static func blockEndDate(for schedule: FocusSchedule, at now: Date) -> Date? {
        guard let endHour = schedule.endTime.hour, let endMinute = schedule.endTime.minute else { return nil }
        let calendar = Calendar.current
        var comps = calendar.dateComponents([.year, .month, .day], from: now)
        comps.hour = endHour
        comps.minute = endMinute
        guard let endToday = calendar.date(from: comps) else { return nil }
        return endToday > now ? endToday : calendar.date(byAdding: .day, value: 1, to: endToday)  // overnight: end is tomorrow
    }

    init(
        viewModel: LimitsViewModel,
        factory: PresentationDependencyFactory,
        existingSchedule: FocusSchedule? = nil,
        initialCategoryName: String? = nil
    ) {
        self.viewModel = viewModel
        self.factory = factory
        self.existingSchedule = existingSchedule
        self.initialCategoryName = initialCategoryName
        _scheduleName = State(initialValue: existingSchedule?.name ?? initialCategoryName ?? "Social Media")
        _appSelection = State(initialValue: Self.makeSelection(from: existingSchedule))
        _startTime = State(initialValue: Self.makeDate(from: existingSchedule?.startTime, fallbackHour: 9))
        _endTime = State(initialValue: Self.makeDate(from: existingSchedule?.endTime, fallbackHour: 17))
        _activeDays = State(initialValue: existingSchedule?.activeDays ?? Set(Weekday.allCases))
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {                    // outer vertical gap between header and form
            SheetHeader(
                title: existingSchedule == nil ? "Create Focus Schedule" : "Edit Focus Schedule",  // sheet title
                isCentered: true,
                titleFont: .title3.weight(.semibold),                 // title font
                topPadding: 20
            )

            if isCurrentlyBlocking {
                activeBlockWarning                                    // orange "cannot edit" banner
            }

            VStack(alignment: .leading, spacing: 20) {                // form row spacing
                categoryPicker      // "Block for <category>"
                appSelector         // "I'll block <n apps>"

                if selectedAppCount > 0 {
                    selectedAppsSection  // horizontal row of app icon tiles
                }

                timeRange           // "from <start> to <end>"
                dayPicker           // "Repeat on" weekday bubbles
                createButton        // primary action
            }
            .disabled(isCurrentlyBlocking)                            // lock all editable controls while actively blocking
            .opacity(isCurrentlyBlocking ? 0.55 : 1)                  // visual cue that controls are locked

            if let existingSchedule {
                deleteSection(for: existingSchedule)                  // red delete (or greyed-out notice if blocking)
            }
        }
        .padding(.horizontal, 20)                                     // outer horizontal padding
        .padding(.bottom, 20)                                         // outer bottom padding
        .limitsCompactSheet(contentHeight: $contentHeight, minHeight: 520, maxHeight: 780)  // sheet detent range
        .familyActivityPicker(isPresented: $showAppPicker, selection: $appSelection)        // Apple app picker
        .sheet(isPresented: $showRemovalConfirmation) {
            if let existingSchedule {
                RemoveLimitConfirmationSheet(
                    title: "Remove this schedule?",
                    subtitle: "Your friends will be notified.",
                    pauseTitle: "Pause until tomorrow",
                    pauseSubtitle: "Schedule resumes tomorrow",
                    deleteTitle: "Delete permanently",
                    onPause: { viewModel.pauseFocusScheduleUntilMidnight(existingSchedule) },
                    onDelete: { viewModel.deleteFocusSchedule(existingSchedule) },
                    onFinish: { dismiss() }
                )
            }
        }
        .task {                                                       // refresh "actively blocked" state every 30s
            while !Task.isCancelled {
                currentDate = Date()
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }

    // MARK: - Active Block Warning  (orange banner shown at top while blocking)

    private var activeBlockWarning: some View {
        HStack(alignment: .top, spacing: 12) {                        // banner row: icon + text
            Image(systemName: "exclamationmark.triangle.fill")        // warning icon
                .font(.system(size: 18, weight: .semibold))           // warning icon size
                .foregroundStyle(Color.orange)                        // warning icon color

            Text("Cannot edit schedule while apps are actively blocked")  // banner text
                .font(.subheadline.weight(.medium))                   // banner text font
                .foregroundStyle(Color.orange)                        // banner text color
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)                                     // banner horizontal padding
        .padding(.vertical, 12)                                       // banner vertical padding
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))  // banner background
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.orange.opacity(0.25), lineWidth: 1)     // banner border
        }
    }

    // MARK: - Category Picker  ("Block for <category>")

    private var categoryPicker: some View {
        HStack(spacing: 8) {                                          // row gap: label <-> pill
            Text("Block for")                                         // leading label
                .font(DSTypography.body)                              // label font
                .foregroundStyle(DSColors.textSecondary)              // label color

            Menu {
                ForEach(FocusScheduleCategory.all, id: \.name) { category in
                    Button {
                        scheduleName = category.name
                    } label: {
                        Label(category.name, systemImage: category.symbol)  // menu item icon + text
                    }
                }
            } label: {
                HStack(spacing: 6) {                                  // pill inner spacing: icon | text | chevron
                    Image(systemName: selectedCategory.symbol)        // category icon
                        .font(.system(size: 15, weight: .semibold))   // icon size
                        .foregroundStyle(.white)                      // icon color

                    Text(scheduleName)                                // category name
                        .font(.subheadline.weight(.semibold))         // name font
                        .foregroundStyle(.white)                      // name color

                    Image(systemName: "chevron.up.chevron.down")      // chevron icon
                        .font(.system(size: 10, weight: .bold))       // chevron size
                        .foregroundStyle(.white.opacity(0.6))         // chevron color
                }
                .padding(.horizontal, 14)                             // pill horizontal padding
                .frame(minHeight: 44)                                 // pill height
                .background(Color.white.opacity(0.08), in: Capsule())                         // pill background
                .overlay { Capsule().stroke(Color.white.opacity(0.16), lineWidth: 1) }        // pill border
            }
        }
    }

    // MARK: - App Selector  ("I'll block <n apps>")

    private var appSelector: some View {
        HStack(spacing: 8) {                                          // row gap: label <-> pill <-> trailing count
            Text("I'll block")                                        // leading label
                .font(DSTypography.body)                              // label font
                .foregroundStyle(DSColors.textSecondary)              // label color

            Button { Task { await openAppPickerWithAuthCheck() } } label: {
                if isCheckingAuth {
                    ProgressView()                                    // loading spinner
                        .tint(.white)
                        .frame(minHeight: 44)                         // pill height (loading)
                        .padding(.horizontal, 14)                     // pill padding (loading)
                } else {
                    HStack(spacing: 6) {                              // pill inner spacing: icon | text
                        Image(systemName: selectedAppCount > 0 ? "checkmark.circle.fill" : "plus")  // pill icon
                            .font(.system(size: 12, weight: .bold))   // pill icon size

                        Text(selectedAppCount > 0 ? "\(selectedAppCount) apps" : "Add apps")  // pill text
                            .font(.subheadline.weight(.semibold))     // pill text font
                    }
                    .foregroundStyle(.white)                          // pill foreground
                    .padding(.horizontal, 14)                         // pill horizontal padding
                    .frame(minHeight: 44)                             // pill height
                    .background(Color.white.opacity(0.08), in: Capsule())                         // pill background
                    .overlay { Capsule().stroke(Color.white.opacity(0.16), lineWidth: 1) }        // pill border
                }
            }
            .buttonStyle(.plain)
            .disabled(isCheckingAuth)
            .alert("Screen Time Permission Required", isPresented: $showAuthDeniedAlert) {       // permission alert
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url, options: [:], completionHandler: nil)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("To block apps, TunnelVision needs Screen Time access. Please enable it in Settings.")
            }

            Spacer(minLength: 8)                                      // pushes count to trailing edge

            if selectedAppCount > 0 {
                Text(selectedAppCount == 1 ? "1 selected" : "\(selectedAppCount) selected")  // trailing count text
                    .font(.caption.weight(.medium))                   // count font
                    .foregroundStyle(DSColors.textSecondary)          // count color
            }
        }
    }

    private func openAppPickerWithAuthCheck() async {
        let authService = factory.system.screenTimeAuthorizationService
        let status = authService.authorizationStatus
        if status == .approved {
            showAppPicker = true
            return
        }
        isCheckingAuth = true
        do {
            try await authService.requestAuthorization()
            if authService.authorizationStatus == .approved {
                showAppPicker = true
            } else {
                showAuthDeniedAlert = true
            }
        } catch {
            showAuthDeniedAlert = true
        }
        isCheckingAuth = false
    }

    // MARK: - Time Range  ("from <start> to <end>")

    private var timeRange: some View {
        HStack(spacing: 12) {                                         // row gap: labels + pickers
            Text("from")                                              // leading label
                .font(DSTypography.body)                              // label font
                .foregroundStyle(DSColors.textSecondary)              // label color

            DatePicker("", selection: $startTime, displayedComponents: .hourAndMinute)  // start time picker
                .labelsHidden()
                .tint(.white)                                         // picker tint

            Text("to")                                                // middle label
                .font(DSTypography.body)                              // label font
                .foregroundStyle(DSColors.textSecondary)              // label color

            DatePicker("", selection: $endTime, displayedComponents: .hourAndMinute)    // end time picker
                .labelsHidden()
                .tint(.white)                                         // picker tint

            Spacer()
        }
    }

    // MARK: - Day Picker  ("Repeat on <weekdays>")

    private var dayPicker: some View {
        VStack(alignment: .leading, spacing: 8) {                     // label above picker
            Text("Repeat on")                                         // section label
                .font(DSTypography.bodySmall)                         // label font
                .foregroundStyle(DSColors.textSecondary)              // label color

            WeekdayPicker(activeDays: $activeDays)                    // Mo Tu We Th Fr Sa Su bubbles
        }
    }

    // MARK: - Create Button

    private var createButton: some View {
        ActionButton(
            title: existingSchedule == nil ? "Create Schedule" : "Update Schedule",  // button title
            style: .primary,                                          // button style (white pill)
            isDisabled: selectedAppCount == 0                         // gated on having apps
        ) {
            let startComponents = Calendar.current.dateComponents([.hour, .minute], from: startTime)
            let endComponents = Calendar.current.dateComponents([.hour, .minute], from: endTime)

            let appTokens = appSelection.applicationTokens.compactMap { try? JSONEncoder().encode($0).base64EncodedString() }
            let categoryTokens = appSelection.categoryTokens.compactMap { try? JSONEncoder().encode($0).base64EncodedString() }
            let webDomainTokens = appSelection.webDomainTokens.compactMap { try? JSONEncoder().encode($0).base64EncodedString() }

            if let existingSchedule {
                viewModel.replaceFocusSchedule(
                    existingSchedule,
                    name: scheduleName,
                    emoji: existingSchedule.emoji,
                    startHour: startComponents.hour ?? 9,
                    startMinute: startComponents.minute ?? 0,
                    endHour: endComponents.hour ?? 17,
                    endMinute: endComponents.minute ?? 0,
                    activeDays: activeDays,
                    blockedApps: [(name: scheduleName, bundleId: nil, appTokens: appTokens, categoryTokens: categoryTokens, webDomainTokens: webDomainTokens)]
                )
            } else {
                viewModel.createFocusSchedule(
                    name: scheduleName, emoji: "",
                    startHour: startComponents.hour ?? 9,
                    startMinute: startComponents.minute ?? 0,
                    endHour: endComponents.hour ?? 17,
                    endMinute: endComponents.minute ?? 0,
                    activeDays: activeDays,
                    blockedApps: [(name: scheduleName, bundleId: nil, appTokens: appTokens, categoryTokens: categoryTokens, webDomainTokens: webDomainTokens)]
                )
            }
            dismiss()
        }
    }

    // MARK: - Delete Section  (red tertiary link, OR greyed-out "blocked until" notice)

    @ViewBuilder
    private func deleteSection(for schedule: FocusSchedule) -> some View {
        if let endLabel = activeBlockEndTimeLabel {
            activeBlockDeleteNotice(endLabel: endLabel)               // greyed out — cannot delete while blocking
        } else {
            HStack {
                Spacer()                                              // center horizontally

                ActionButton(
                    title: "Delete Schedule",                         // button title
                    style: .tertiary,                                 // button style (transparent text link)
                    foregroundColor: .red                             // button color
                ) {
                    showRemovalConfirmation = true                    // defer actual delete to the confirmation sheet
                }

                Spacer()
            }
        }
    }

    /// Greyed-out pill shown in place of "Delete Schedule" while the block window is active.
    private func activeBlockDeleteNotice(endLabel: String) -> some View {
        HStack(spacing: 12) {                                         // notice row: icon + text
            Image(systemName: "trash")                                // trash icon
                .font(.system(size: 18, weight: .semibold))           // trash icon size
                .foregroundStyle(.white.opacity(0.55))                // trash icon color (disabled)

            VStack(alignment: .leading, spacing: 2) {                 // title over subtitle
                Text("Delete Schedule")                               // disabled title
                    .font(.headline.weight(.semibold))                // title font
                    .foregroundStyle(.white.opacity(0.55))            // title color (disabled)

                Text("Apps are blocked until \(endLabel)")            // disabled subtitle
                    .font(.footnote)                                  // subtitle font
                    .foregroundStyle(.white.opacity(0.4))             // subtitle color
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)                                     // notice horizontal padding
        .padding(.vertical, 14)                                       // notice vertical padding
        .frame(maxWidth: .infinity, alignment: .leading)              // full-width pill
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))  // notice background
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)      // notice border
        }
    }

    // MARK: - Selected Apps Section  (horizontal row of tiles below "I'll block")

    private var selectedAppsSection: some View {
        ScrollView(.horizontal) {                                     // horizontal scroller
            LazyHStack(spacing: 12) {                                 // spacing between tiles
                ForEach(selectedApplicationTokens, id: \.self) { token in       // app tokens (real app icons)
                    selectedAppCard {
                        Label(token)                                  // app icon
                            .labelStyle(.iconOnly)
                            .font(.system(size: 64))                  // icon size (app)
                    } removeAction: {
                        removeApplicationToken(token)
                    }
                }

                ForEach(selectedCategoryTokens, id: \.self) { token in          // category tokens (SF symbols)
                    selectedAppCard {
                        Label(token)                                  // category icon
                            .labelStyle(.iconOnly)
                            .font(.system(size: 60))                  // icon size (category)
                            .foregroundStyle(.white)                  // icon color
                    } removeAction: {
                        removeCategoryToken(token)
                    }
                }
            }
            .padding(.top, 8)                                         // top padding (room for X badge)
            .padding(.horizontal, 6)                                  // horizontal padding (room for X badge)
        }
        .scrollIndicators(.hidden)
        .frame(height: 92)                                            // scroll area height
    }

    // MARK: - Selected App Card  (single 72×72 tile with X remove badge)

    private func selectedAppCard<Content: View>(
        @ViewBuilder content: () -> Content,
        removeAction: @escaping () -> Void
    ) -> some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)    // card background shape
                .fill(Color.white.opacity(0.08))                      // card background color
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)  // card border
                }
                .frame(width: 72, height: 72)                         // card size

            content()
                .frame(width: 72, height: 72)                         // icon frame (matches card)

            Button(action: removeAction) {
                Image(systemName: "xmark")                            // X icon
                    .font(.system(size: 11, weight: .bold))           // X icon size
                    .foregroundStyle(.white)                          // X icon color
                    .frame(width: 26, height: 26)                     // X badge size
                    .background(Color.red, in: Circle())              // X badge background
            }
            .accessibilityLabel("Remove")
            .buttonStyle(.plain)
            .offset(x: 8, y: -8)                                      // X badge overhang
        }
        .padding(.trailing, 8)                                        // room for X overhang between tiles
    }

    private func removeApplicationToken(_ token: ApplicationToken) {
        var applicationTokens = appSelection.applicationTokens
        applicationTokens.remove(token)
        appSelection.applicationTokens = applicationTokens
    }

    private func removeCategoryToken(_ token: ActivityCategoryToken) {
        var categoryTokens = appSelection.categoryTokens
        categoryTokens.remove(token)
        appSelection.categoryTokens = categoryTokens
    }

    private static func makeSelection(from schedule: FocusSchedule?) -> FamilyActivitySelection {
        var selection = FamilyActivitySelection()
        let apps = schedule?.blockedApps.flatMap(\.appTokens) ?? []
        let categories = schedule?.blockedApps.flatMap(\.categoryTokens) ?? []
        selection.applicationTokens = FamilyActivityUtils.decodeAppTokens(from: apps)
        selection.categoryTokens = FamilyActivityUtils.decodeCategoryTokens(from: categories)
        return selection
    }

    private static func makeDate(from components: DateComponents?, fallbackHour: Int) -> Date {
        Calendar.current.date(
            from: DateComponents(
                hour: components?.hour ?? fallbackHour,
                minute: components?.minute ?? 0
            )
        ) ?? .now
    }
}

// MARK: - Previews

#Preview("Add Focus Schedule") {
    AddFocusScheduleSheet(viewModel: .preview(), factory: MockAppContainer())
}
