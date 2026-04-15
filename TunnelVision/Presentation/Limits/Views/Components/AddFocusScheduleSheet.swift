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

    @State private var scheduleName: String = "Social Media"
    @State private var appSelection = FamilyActivitySelection()
    @State private var showAppPicker = false
    @State private var startTime = Calendar.current.date(from: DateComponents(hour: 9, minute: 0)) ?? .now
    @State private var endTime = Calendar.current.date(from: DateComponents(hour: 17, minute: 0)) ?? .now
    @State private var activeDays: Set<Weekday> = Set(Weekday.allCases)
    @State private var contentHeight: CGFloat = 400
    @State private var showAuthDeniedAlert = false
    @State private var isCheckingAuth = false

    private var selectedAppCount: Int {
        appSelection.applicationTokens.count + appSelection.categoryTokens.count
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

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SheetHeader(
                title: existingSchedule == nil ? "Create Focus Schedule" : "Edit Focus Schedule",
                isCentered: true,
                titleFont: .title3.weight(.semibold),
                topPadding: 20
            )

            VStack(alignment: .leading, spacing: 20) {
                categoryPicker
                appSelector

                if selectedAppCount > 0 {
                    selectedAppsSection
                }

                timeRange
                dayPicker
                createButton

                if let existingSchedule {
                    deleteButton(for: existingSchedule)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
        .limitsCompactSheet(contentHeight: $contentHeight, minHeight: 360, maxHeight: 520)
        .familyActivityPicker(isPresented: $showAppPicker, selection: $appSelection)
    }

    // MARK: - Category Picker

    private var categoryPicker: some View {
        HStack(spacing: 8) {
            Text("Block for")
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textSecondary)

            Menu {
                ForEach(FocusScheduleCategory.all, id: \.name) { category in
                    Button {
                        scheduleName = category.name
                    } label: {
                        Label(category.name, systemImage: category.symbol)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: selectedCategory.symbol)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)

                    Text(scheduleName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(Color.white.opacity(0.08), in: Capsule())
                .overlay { Capsule().stroke(Color.white.opacity(0.16), lineWidth: 1) }
            }
        }
    }

    // MARK: - App Selector

    private var appSelector: some View {
        HStack(spacing: 8) {
            Text("I'll block")
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textSecondary)

            Button { Task { await openAppPickerWithAuthCheck() } } label: {
                if isCheckingAuth {
                    ProgressView()
                        .tint(.white)
                        .frame(minHeight: 44)
                        .padding(.horizontal, 14)
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: selectedAppCount > 0 ? "checkmark.circle.fill" : "plus")
                            .font(.system(size: 12, weight: .bold))

                        Text(selectedAppCount > 0 ? "\(selectedAppCount) apps" : "Add apps")
                            .font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(Color.white.opacity(0.08), in: Capsule())
                    .overlay { Capsule().stroke(Color.white.opacity(0.16), lineWidth: 1) }
                }
            }
            .buttonStyle(.plain)
            .disabled(isCheckingAuth)
            .alert("Screen Time Permission Required", isPresented: $showAuthDeniedAlert) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("To block apps, TunnelVision needs Screen Time access. Please enable it in Settings.")
            }

            Spacer(minLength: 8)

            if selectedAppCount > 0 {
                Text(selectedAppCount == 1 ? "1 selected" : "\(selectedAppCount) selected")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(DSColors.textSecondary)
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

    // MARK: - Time Range

    private var timeRange: some View {
        HStack(spacing: 12) {
            Text("from")
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textSecondary)

            DatePicker("", selection: $startTime, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .tint(.white)

            Text("to")
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textSecondary)

            DatePicker("", selection: $endTime, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .tint(.white)

            Spacer()
        }
    }

    // MARK: - Day Picker

    private var dayPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Repeat on")
                .font(DSTypography.bodySmall)
                .foregroundStyle(DSColors.textSecondary)

            WeekdayPicker(activeDays: $activeDays)
        }
    }

    // MARK: - Create Button

    private var createButton: some View {
        ActionButton(
            title: existingSchedule == nil ? "Create Schedule" : "Update Schedule",
            style: .primary,
            isDisabled: selectedAppCount == 0
        ) {
            let startComponents = Calendar.current.dateComponents([.hour, .minute], from: startTime)
            let endComponents = Calendar.current.dateComponents([.hour, .minute], from: endTime)

            let appTokens = appSelection.applicationTokens.compactMap { try? JSONEncoder().encode($0).base64EncodedString() }
            let categoryTokens = appSelection.categoryTokens.compactMap { try? JSONEncoder().encode($0).base64EncodedString() }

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
                    blockedApps: [(name: scheduleName, bundleId: nil, appTokens: appTokens, categoryTokens: categoryTokens)]
                )
            } else {
                viewModel.createFocusSchedule(
                    name: scheduleName, emoji: "",
                    startHour: startComponents.hour ?? 9,
                    startMinute: startComponents.minute ?? 0,
                    endHour: endComponents.hour ?? 17,
                    endMinute: endComponents.minute ?? 0,
                    activeDays: activeDays,
                    blockedApps: [(name: scheduleName, bundleId: nil, appTokens: appTokens, categoryTokens: categoryTokens)]
                )
            }
            dismiss()
        }
    }

    private func deleteButton(for schedule: FocusSchedule) -> some View {
        HStack {
            Spacer()

            ActionButton(
                title: "Delete Schedule",
                style: .tertiary,
                foregroundColor: .red
            ) {
                viewModel.deleteFocusSchedule(schedule)
                dismiss()
            }

            Spacer()
        }
    }

    private var selectedAppsSection: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 14) {
                ForEach(selectedApplicationTokens, id: \.self) { token in
                    selectedAppCard {
                        Label(token)
                            .labelStyle(.iconOnly)
                            .font(.system(size: 58))
                    } removeAction: {
                        removeApplicationToken(token)
                    }
                }

                ForEach(selectedCategoryTokens, id: \.self) { token in
                    selectedAppCard {
                        Label(token)
                            .labelStyle(.iconOnly)
                            .font(.system(size: 54))
                            .foregroundStyle(.white)
                    } removeAction: {
                        removeCategoryToken(token)
                    }
                }
            }
            .padding(.top, 8)
            .padding(.horizontal, 6)
        }
        .scrollIndicators(.hidden)
        .frame(height: 110)
    }

    private func selectedAppCard<Content: View>(
        @ViewBuilder content: () -> Content,
        removeAction: @escaping () -> Void
    ) -> some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                }
                .frame(width: 94, height: 94)

            content()
                .frame(width: 94, height: 94)

            Button(action: removeAction) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Color.red, in: Circle())
            }
            .buttonStyle(.plain)
            .offset(x: 10, y: -10)
        }
        .padding(.trailing, 10)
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
