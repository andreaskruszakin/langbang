import SwiftUI
import FamilyControls

struct AddDailyLimitSheet: View {
    let viewModel: LimitsViewModel
    let factory: PresentationDependencyFactory
    let existingLimit: DailyLimit?
    @Environment(\.dismiss) private var dismiss

    @State private var appSelection = FamilyActivitySelection()
    @State private var showAppPicker = false
    @State private var selectedMinutes: Int = 30
    @State private var activeDays: Set<Weekday> = Set(Weekday.allCases)
    @State private var contentHeight: CGFloat = 360
    @State private var showAuthDeniedAlert = false
    @State private var isCheckingAuth = false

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
        appSelection.applicationTokens.count + appSelection.categoryTokens.count
    }

    private var selectionSummaryLabel: String {
        if selectedAppCount == 0 { return "Select Apps" }
        if selectedAppCount == 1 { return "1 app" }
        return "\(selectedAppCount) apps"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SheetHeader(
                title: existingLimit == nil ? "Set an App Limit" : "Edit App Limit",
                isCentered: true,
                titleFont: .title3.weight(.semibold),
                topPadding: 20
            )

            VStack(alignment: .leading, spacing: 20) {
                sentenceBuilder
                dayPicker
                primaryActionButton

                if let existingLimit {
                    deleteButton(for: existingLimit)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
        .limitsCompactSheet(contentHeight: $contentHeight, minHeight: 330, maxHeight: 500)
        .familyActivityPicker(isPresented: $showAppPicker, selection: $appSelection)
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
                    UIApplication.shared.open(url)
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
            if let existingLimit {
                viewModel.replaceDailyLimit(
                    existingLimit,
                    appName: selectionSummaryLabel,
                    minutesPerDay: selectedMinutes,
                    activeDays: activeDays,
                    appTokens: appTokens,
                    categoryTokens: categoryTokens
                )
            } else {
                viewModel.createDailyLimit(
                    appName: selectionSummaryLabel,
                    minutesPerDay: selectedMinutes,
                    activeDays: activeDays,
                    appTokens: appTokens,
                    categoryTokens: categoryTokens
                )
            }
            dismiss()
        }
    }

    private func deleteButton(for limit: DailyLimit) -> some View {
        HStack {
            Spacer()

            ActionButton(
                title: "Delete Limit",
                style: .tertiary,
                foregroundColor: .red
            ) {
                viewModel.deleteDailyLimit(limit)
                dismiss()
            }

            Spacer()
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
