import SwiftUI
import FamilyControls

struct AddDailyLimitSheet: View {
    let viewModel: LimitsViewModel
    let factory: PresentationDependencyFactory
    @Environment(\.dismiss) private var dismiss

    @State private var appSelection = FamilyActivitySelection()
    @State private var showAppPicker = false
    @State private var selectedMinutes: Int = 30
    @State private var activeDays: Set<Weekday> = Set(Weekday.allCases)

    private let minuteOptions = [1, 5, 10, 15, 30, 45, 60, 90]

    private var selectedAppCount: Int {
        appSelection.applicationTokens.count + appSelection.categoryTokens.count
    }

    private var appLabel: String {
        if selectedAppCount == 0 { return "Select Apps" }
        if selectedAppCount == 1 { return "1 app" }
        return "\(selectedAppCount) apps"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Set an App Limit")
                .font(DSTypography.title3)
                .foregroundStyle(DSColors.textPrimary)

            sentenceBuilder

            if selectedAppCount > 0 {
                SelectedAppsList(selection: appSelection)
                    .id(selectionIdentifier)
            }

            dayPicker
            Spacer()
            setLimitButton
        }
        .padding(.horizontal, DSSpacing.screenPadding)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .familyActivityPicker(isPresented: $showAppPicker, selection: $appSelection)
    }

    // MARK: - Sentence Builder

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
        Button { showAppPicker = true } label: {
            HStack(spacing: 6) {
                Text(appLabel)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)

                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay { Capsule().stroke(Color.white.opacity(0.18)) }
        }
        .buttonStyle(.plain)
    }

    private var minutesPickerButton: some View {
        Menu {
            ForEach(minuteOptions, id: \.self) { minutes in
                Button("\(minutes) min") {
                    selectedMinutes = minutes
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text("\(selectedMinutes) min")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)

                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay { Capsule().stroke(Color.white.opacity(0.18)) }
        }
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

    private var setLimitButton: some View {
        ActionButton(title: "Set App Limit", style: .primary, isDisabled: selectedAppCount == 0) {
            let appTokens = appSelection.applicationTokens.compactMap { try? JSONEncoder().encode($0).base64EncodedString() }
            let categoryTokens = appSelection.categoryTokens.compactMap { try? JSONEncoder().encode($0).base64EncodedString() }
            viewModel.createDailyLimit(
                appName: appLabel,
                minutesPerDay: selectedMinutes,
                activeDays: activeDays,
                appTokens: appTokens,
                categoryTokens: categoryTokens
            )
            dismiss()
        }
    }

    private var selectionIdentifier: Int {
        var hasher = Hasher()
        hasher.combine(appSelection.applicationTokens)
        hasher.combine(appSelection.categoryTokens)
        return hasher.finalize()
    }
}

// MARK: - Previews

#Preview("Add Daily Limit") {
    AddDailyLimitSheet(viewModel: .preview(), factory: MockAppContainer())
}
