import SwiftUI
import FamilyControls

struct AddDailyLimitSheet: View {
    let viewModel: LimitsViewModel
    let factory: PresentationDependencyFactory
    let existingLimit: DailyLimit?
    @Environment(\.dismiss) private var dismiss

    // MARK: - State

    @State private var appSelection = FamilyActivitySelection()   // apps + categories in this limit
    @State private var showAppPicker = false                      // FamilyActivityPicker presentation
    @State private var selectedMinutes: Int = 30                  // minutes-per-day threshold
    @State private var activeDays: Set<Weekday> = Set(Weekday.allCases)  // weekday recurrence
    @State private var contentHeight: CGFloat = 360               // sheet height driver
    @State private var showAuthDeniedAlert = false
    @State private var isCheckingAuth = false
    @State private var currentDate: Date = .now                   // ticks every 30s so "exhausted" state stays fresh
    @State private var activeBlockExpiry: Date? = nil             // midnight expiry if limit is currently exhausted
    @State private var showRemovalConfirmation = false            // presents "Pause / Delete permanently" sheet

    private let minuteOptions = [0, 1, 5, 10, 15, 30, 45, 60, 90]

    init(
        viewModel: LimitsViewModel,
        factory: PresentationDependencyFactory,
        existingLimit: DailyLimit? = nil
    ) {
        self.viewModel = viewModel
        self.factory = factory
        self.existingLimit = existingLimit
        _appSelection = State(initialValue: Self.makeSelection(
            appTokens: existingLimit?.appTokens ?? [],
            categoryTokens: existingLimit?.categoryTokens ?? []
        ))
        _selectedMinutes = State(initialValue: existingLimit?.minutesPerDay ?? 30)
        _activeDays = State(initialValue: existingLimit?.activeDays ?? Set(Weekday.allCases))
    }

    private var selectedAppCount: Int {
        appSelection.applicationTokens.count
            + appSelection.categoryTokens.count
            + appSelection.webDomainTokens.count      // include websites so the save button isn't disabled when only a domain is picked
    }

    private var selectionSummaryLabel: String {
        if selectedAppCount == 0 { return "Select Apps" }
        if selectedAppCount == 1 { return "1 app" }
        return "\(selectedAppCount) apps"
    }

    // MARK: - Active Block Detection

    /// True when the existing limit has hit its threshold today and is currently blocking.
    private var isLimitExhausted: Bool {
        guard let expiry = activeBlockExpiry else { return false }
        return expiry > currentDate
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {                    // outer vertical gap between header and form
            SheetHeader(
                title: existingLimit == nil ? "Set an App Limit" : "Edit App Limit",  // sheet title
                isCentered: true,
                titleFont: .title3.weight(.semibold),                 // title font
                topPadding: 20
            )

            if isLimitExhausted {
                exhaustedLimitWarning                                 // orange "cannot edit" banner
            }

            VStack(alignment: .leading, spacing: 20) {                // form row spacing
                sentenceBuilder      // "I'll open <apps> for no more than <n> min per day"
                dayPicker            // "on these days:"
                primaryActionButton  // primary create/update action
            }
            .disabled(isLimitExhausted)                               // lock all editable controls while limit is blocking
            .opacity(isLimitExhausted ? 0.55 : 1)                     // visual cue that controls are locked

            if let existingLimit {
                deleteSection(for: existingLimit)                     // red delete (or greyed-out notice if exhausted)
            }
        }
        .padding(.horizontal, 20)                                     // outer horizontal padding
        .padding(.bottom, 20)                                         // outer bottom padding
        .limitsCompactSheet(contentHeight: $contentHeight, minHeight: 330, maxHeight: 560)  // sheet detent range
        .familyActivityPicker(isPresented: $showAppPicker, selection: $appSelection)        // Apple app picker
        .sheet(isPresented: $showRemovalConfirmation) {
            if let existingLimit {
                RemoveLimitConfirmationSheet(
                    title: "Remove this limit?",
                    subtitle: "Your friends will be notified.",
                    pauseTitle: "Pause until tomorrow",
                    pauseSubtitle: "Limit comes back at midnight",
                    deleteTitle: "Delete permanently",
                    onPause: { viewModel.pauseDailyLimitUntilMidnight(existingLimit) },
                    onDelete: { viewModel.deleteDailyLimit(existingLimit) },
                    onFinish: { dismiss() }
                )
            }
        }
        .task {                                                       // refresh "exhausted" state every 30s
            while !Task.isCancelled {
                currentDate = Date()
                if let id = existingLimit?.id {
                    activeBlockExpiry = viewModel.activeDailyLimitExpiry(for: id)
                }
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }

    // MARK: - Exhausted Warning  (orange banner shown at top while limit is blocking)

    private var exhaustedLimitWarning: some View {
        HStack(alignment: .top, spacing: 12) {                        // banner row: icon + text
            Image(systemName: "exclamationmark.triangle.fill")        // warning icon
                .font(.system(size: 18, weight: .semibold))           // warning icon size
                .foregroundStyle(Color.orange)                        // warning icon color

            Text("Cannot edit limit while apps are actively blocked") // banner text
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

    // MARK: - Sentence Builder

    private var isAlwaysBlocked: Bool { selectedMinutes == 0 }

    private var sentenceBuilder: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Text("I'll open")
                    .font(DSTypography.body)
                    .foregroundStyle(DSColors.textSecondary)

                appPickerButton
            }

            HStack(spacing: 8) {
                Text("for no more than")
                    .font(DSTypography.body)
                    .foregroundStyle(DSColors.textSecondary)

                minutesPickerButton

                Text("per day")
                    .font(DSTypography.body)
                    .foregroundStyle(DSColors.textSecondary)
            }
        }
    }

    private var appPickerButton: some View {
        Button { Task { await openAppPickerWithAuthCheck() } } label: {
            if isCheckingAuth {
                ProgressView()
                    .tint(.white)
                    .frame(height: 44)
            } else {
                LimitsSelectionPill(selection: appSelection)
            }
        }
        .buttonStyle(.plain)
        .disabled(isCheckingAuth)
        .alert("Screen Time Permission Required", isPresented: $showAuthDeniedAlert) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("To block apps, TunnelVision needs Screen Time access. Please enable it in Settings.")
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

    private var minutesPickerButton: some View {
        Menu {
            ForEach(minuteOptions, id: \.self) { minutes in
                Button(minuteLabel(for: minutes)) {
                    selectedMinutes = minutes
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(minuteLabel(for: selectedMinutes))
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

    private func minuteLabel(for minutes: Int) -> String {
        minutes == 0 ? "0 min" : "\(minutes) min"
    }

    // MARK: - Day Picker

    private var dayPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("on these days:")
                .font(DSTypography.bodySmall)
                .foregroundStyle(DSColors.textSecondary)

            WeekdayPicker(activeDays: $activeDays)
        }
    }

    // MARK: - Set Limit Button

    private var primaryActionButton: some View {
        ActionButton(
            title: isAlwaysBlocked
                ? (existingLimit == nil ? "Block Apps" : "Update Block")
                : (existingLimit == nil ? "Set App Limit" : "Update Limit"),
            style: .primary,
            isDisabled: selectedAppCount == 0
        ) {
            let appTokens = appSelection.applicationTokens.compactMap { try? JSONEncoder().encode($0).base64EncodedString() }
            let categoryTokens = appSelection.categoryTokens.compactMap { try? JSONEncoder().encode($0).base64EncodedString() }
            let webDomainTokens = appSelection.webDomainTokens.compactMap { try? JSONEncoder().encode($0).base64EncodedString() }
            if let existingLimit {
                viewModel.replaceDailyLimit(
                    existingLimit,
                    appName: selectionSummaryLabel,
                    minutesPerDay: selectedMinutes,
                    activeDays: activeDays,
                    appTokens: appTokens,
                    categoryTokens: categoryTokens,
                    webDomainTokens: webDomainTokens
                )
            } else {
                viewModel.createDailyLimit(
                    appName: selectionSummaryLabel,
                    minutesPerDay: selectedMinutes,
                    activeDays: activeDays,
                    appTokens: appTokens,
                    categoryTokens: categoryTokens,
                    webDomainTokens: webDomainTokens
                )
            }
            dismiss()
        }
    }

    // MARK: - Delete Section  (red tertiary link, OR greyed-out "after midnight" notice)

    @ViewBuilder
    private func deleteSection(for limit: DailyLimit) -> some View {
        if isLimitExhausted {
            exhaustedLimitDeleteNotice                                // greyed out — cannot delete until midnight
        } else {
            HStack {
                Spacer()                                              // center horizontally

                ActionButton(
                    title: "Delete Limit",                            // button title
                    style: .tertiary,                                 // button style (transparent text link)
                    foregroundColor: .red                             // button color
                ) {
                    showRemovalConfirmation = true                    // defer actual delete to the confirmation sheet
                }

                Spacer()
            }
        }
    }

    /// Greyed-out pill shown in place of "Delete Limit" while the limit is blocking.
    private var exhaustedLimitDeleteNotice: some View {
        HStack(spacing: 12) {                                         // notice row: icon + text
            Image(systemName: "trash")                                // trash icon
                .font(.system(size: 18, weight: .semibold))           // trash icon size
                .foregroundStyle(.white.opacity(0.55))                // trash icon color (disabled)

            VStack(alignment: .leading, spacing: 2) {                 // title over subtitle
                Text("Delete Limit")                                  // disabled title
                    .font(.headline.weight(.semibold))                // title font
                    .foregroundStyle(.white.opacity(0.55))            // title color (disabled)

                Text("Apps have hit their limit — delete after midnight")  // disabled subtitle
                    .font(.footnote)                                  // subtitle font
                    .foregroundStyle(.white.opacity(0.4))             // subtitle color
                    .fixedSize(horizontal: false, vertical: true)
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

    private static func makeSelection(appTokens: [String], categoryTokens: [String]) -> FamilyActivitySelection {
        var selection = FamilyActivitySelection()
        selection.applicationTokens = FamilyActivityUtils.decodeAppTokens(from: appTokens)
        selection.categoryTokens = FamilyActivityUtils.decodeCategoryTokens(from: categoryTokens)
        return selection
    }
}

// MARK: - Previews

#Preview("Add Daily Limit") {
    AddDailyLimitSheet(viewModel: .preview(), factory: MockAppContainer())
}
