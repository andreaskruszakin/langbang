import SwiftUI
import FamilyControls

struct AddAlwaysBlockedSheet: View {
    let viewModel: LimitsViewModel
    let factory: PresentationDependencyFactory
    let existingApp: BlockedAppInfo?
    @Environment(\.dismiss) private var dismiss

    @State private var appSelection = FamilyActivitySelection()
    @State private var showAppPicker = false
    @State private var activeDays: Set<Weekday> = Set(Weekday.allCases)
    @State private var contentHeight: CGFloat = 360
    @State private var showAuthDeniedAlert = false
    @State private var isCheckingAuth = false
    @State private var showRemovalConfirmation = false       // presents "Pause / Delete permanently" sheet

    private var selectedAppCount: Int {
        appSelection.applicationTokens.count
            + appSelection.categoryTokens.count
            + appSelection.webDomainTokens.count      // include websites so the save button enables
    }

    init(viewModel: LimitsViewModel, factory: PresentationDependencyFactory, existingApp: BlockedAppInfo? = nil) {
        self.viewModel = viewModel
        self.factory = factory
        self.existingApp = existingApp
        _appSelection = State(initialValue: Self.makeSelection(from: existingApp))
        _activeDays = State(initialValue: existingApp?.activeDays ?? Set(Weekday.allCases))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SheetHeader(
                title: existingApp == nil ? "Always Block Apps" : "Edit Always Blocked",
                isCentered: false,
                titleFont: .title3.weight(.semibold),
                topPadding: 20
            )

            VStack(alignment: .leading, spacing: 20) {
                sentenceBuilder
                dayPicker
                blockButton

                if let existingApp {
                    deleteButton(for: existingApp)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
        .limitsCompactSheet(contentHeight: $contentHeight, minHeight: 340, maxHeight: 500)
        .familyActivityPicker(isPresented: $showAppPicker, selection: $appSelection)
        .sheet(isPresented: $showRemovalConfirmation) {
            if let existingApp {
                RemoveLimitConfirmationSheet(
                    title: "Remove this block?",
                    subtitle: "Your friends will be notified.",
                    pauseTitle: "Pause until tomorrow",
                    pauseSubtitle: "Block comes back at midnight",
                    deleteTitle: "Delete permanently",
                    onPause: { viewModel.pauseAlwaysBlockedAppUntilMidnight(existingApp) },
                    onDelete: { viewModel.removeAlwaysBlockedApp(existingApp) },
                    onFinish: { dismiss() }                 // close the parent edit sheet after confirm/pause/delete
                )
            }
        }
    }

    private var sentenceBuilder: some View {
        HStack(spacing: 8) {
            Text("I won't open")
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textSecondary)

            appPickerButton
        }
    }

    private var dayPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("on these days:")
                .font(DSTypography.bodySmall)
                .foregroundStyle(DSColors.textSecondary)

            WeekdayPicker(activeDays: $activeDays)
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

    private var blockButton: some View {
        ActionButton(
            title: existingApp == nil ? "Always Block" : "Update Block",
            style: .primary,
            isDisabled: selectedAppCount == 0
        ) {
            if let existingApp {
                viewModel.replaceAlwaysBlockedApp(existingApp, with: appSelection, activeDays: activeDays)
            } else {
                viewModel.addAlwaysBlocked(selection: appSelection, activeDays: activeDays)
            }
            dismiss()
        }
    }

    private func deleteButton(for app: BlockedAppInfo) -> some View {
        HStack {
            Spacer()

            ActionButton(
                title: "Delete Block",
                style: .tertiary,
                foregroundColor: .red
            ) {
                showRemovalConfirmation = true             // defer actual delete to the confirmation sheet
            }

            Spacer()
        }
    }

    private static func makeSelection(from app: BlockedAppInfo?) -> FamilyActivitySelection {
        var selection = FamilyActivitySelection()
        selection.applicationTokens = FamilyActivityUtils.decodeAppTokens(from: app?.appTokens ?? [])
        selection.categoryTokens = FamilyActivityUtils.decodeCategoryTokens(from: app?.categoryTokens ?? [])
        return selection
    }
}

#Preview("Add Always Blocked") {
    AddAlwaysBlockedSheet(viewModel: .preview(), factory: MockAppContainer())
        .preferredColorScheme(.dark)
}
