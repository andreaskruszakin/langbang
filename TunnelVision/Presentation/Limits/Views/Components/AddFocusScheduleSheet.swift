import SwiftUI
import FamilyControls

struct AddFocusScheduleSheet: View {
    let viewModel: LimitsViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var scheduleName: String = "Social Media"
    @State private var appSelection = FamilyActivitySelection()
    @State private var showAppPicker = false
    @State private var startTime = Calendar.current.date(from: DateComponents(hour: 9, minute: 0)) ?? .now
    @State private var endTime = Calendar.current.date(from: DateComponents(hour: 17, minute: 0)) ?? .now
    @State private var activeDays: Set<Weekday> = Set(Weekday.allCases)

    private var selectedAppCount: Int {
        appSelection.applicationTokens.count + appSelection.categoryTokens.count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Create Focus Schedule")
                    .font(DSTypography.title3)
                    .foregroundStyle(DSColors.textPrimary)

                categoryPicker
                appSelector

                if selectedAppCount > 0 {
                    SelectedAppsList(selection: appSelection)
                        .id(selectionIdentifier)
                }

                timeRange
                dayPicker
            }
            .padding(.horizontal, DSSpacing.screenPadding)
            .padding(.top, 24)
            .padding(.bottom, 100)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            createButton
                .padding(.horizontal, DSSpacing.screenPadding)
                .padding(.vertical, 16)
                .background(
                    LinearGradient(
                        colors: [.black.opacity(0), .black.opacity(0.8), .black],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .familyActivityPicker(isPresented: $showAppPicker, selection: $appSelection)
    }

    // MARK: - Category Picker

    private var categoryPicker: some View {
        HStack(spacing: 8) {
            Text("Block for")
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textSecondary)

            Menu {
                Button("Social Media") { scheduleName = "Social Media" }
                Button("Entertainment") { scheduleName = "Entertainment" }
                Button("Games") { scheduleName = "Games" }
                Button("News") { scheduleName = "News" }
            } label: {
                HStack(spacing: 6) {
                    Text(scheduleName)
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
    }

    // MARK: - App Selector

    private var appSelector: some View {
        HStack(spacing: 8) {
            Text("I'll block")
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textSecondary)

            Button { showAppPicker = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: selectedAppCount > 0 ? "checkmark.circle.fill" : "plus")
                        .font(.system(size: 12, weight: .bold))

                    Text(selectedAppCount > 0 ? "\(selectedAppCount) apps" : "Add apps")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay { Capsule().stroke(Color.white.opacity(0.18)) }
            }
            .buttonStyle(.plain)
        }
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
        ActionButton(title: "Create Schedule", style: .primary, isDisabled: selectedAppCount == 0) {
            let startComponents = Calendar.current.dateComponents([.hour, .minute], from: startTime)
            let endComponents = Calendar.current.dateComponents([.hour, .minute], from: endTime)

            let appTokens = appSelection.applicationTokens.compactMap { try? JSONEncoder().encode($0).base64EncodedString() }
            let categoryTokens = appSelection.categoryTokens.compactMap { try? JSONEncoder().encode($0).base64EncodedString() }

            viewModel.createFocusSchedule(
                name: scheduleName, emoji: "",
                startHour: startComponents.hour ?? 9,
                startMinute: startComponents.minute ?? 0,
                endHour: endComponents.hour ?? 17,
                endMinute: endComponents.minute ?? 0,
                activeDays: activeDays,
                blockedApps: [(name: scheduleName, bundleId: nil, appTokens: appTokens, categoryTokens: categoryTokens)]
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

#Preview("Add Focus Schedule") {
    AddFocusScheduleSheet(viewModel: .preview())
}
