import SwiftUI
import FamilyControls

struct AddAlwaysBlockedSheet: View {
    let viewModel: LimitsViewModel
    let existingApp: BlockedAppInfo?
    @Environment(\.dismiss) private var dismiss

    @State private var appSelection = FamilyActivitySelection()
    @State private var showAppPicker = false
    @State private var activeDays: Set<Weekday> = Set(Weekday.allCases)
    @State private var contentHeight: CGFloat = 360

    private var selectedAppCount: Int {
        appSelection.applicationTokens.count + appSelection.categoryTokens.count
    }

    init(viewModel: LimitsViewModel, existingApp: BlockedAppInfo? = nil) {
        self.viewModel = viewModel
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
        Button { showAppPicker = true } label: {
            LimitsSelectionPill(selection: appSelection)
        }
        .buttonStyle(.plain)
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
                viewModel.removeAlwaysBlockedApp(app)
                dismiss()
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
    AddAlwaysBlockedSheet(viewModel: .preview())
        .preferredColorScheme(.dark)
}
