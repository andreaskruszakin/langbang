import SwiftUI

struct EditLimitsView: View {
    let viewModel: LimitsViewModel
    let factory: PresentationDependencyFactory

    @State private var showAddDailyLimit = false
    @State private var showAddFocusSchedule = false
    @State private var focusSchedulePresetName: String?
    @State private var editingDailyLimit: DailyLimit?
    @State private var editingFocusSchedule: FocusSchedule?

    private let horizontalCardInset: CGFloat = 8

    private var hasDailyLimits: Bool {
        !viewModel.dailyLimits.isEmpty
    }

    private var hasFocusSchedules: Bool {
        !viewModel.focusSchedules.isEmpty
    }

    init(viewModel: LimitsViewModel, factory: PresentationDependencyFactory? = nil) {
        self.viewModel = viewModel
        // Factory is nil in previews — FamilyActivityPicker still works without it
        self.factory = factory ?? MockAppContainer()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.sectionSpacing) {
                dailyLimitsSection
                focusSchedulesSection
            }
            .padding(.horizontal, horizontalCardInset)
            .padding(.top, 12)
            .padding(.bottom, 24)
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: viewModel.dailyLimits.map(\.id))
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: viewModel.focusSchedules.map(\.id))
        }
        .scrollIndicators(.hidden)
        .navigationTitle("Limits")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAddDailyLimit) {
            AddDailyLimitSheet(viewModel: viewModel, factory: factory)
        }
        .sheet(isPresented: $showAddFocusSchedule, onDismiss: {
            focusSchedulePresetName = nil
        }) {
            AddFocusScheduleSheet(
                viewModel: viewModel,
                factory: factory,
                initialCategoryName: focusSchedulePresetName
            )
        }
        .sheet(item: $editingDailyLimit) { limit in
            AddDailyLimitSheet(viewModel: viewModel, factory: factory, existingLimit: limit)
        }
        .sheet(item: $editingFocusSchedule) { schedule in
            AddFocusScheduleSheet(viewModel: viewModel, factory: factory, existingSchedule: schedule)
        }
        .background(alignment: .top) {
            LimitsTopFluidLight()
        }
        .appBackground()
    }

    // MARK: - Daily Limits

    private var dailyLimitsSection: some View {
        LimitsGroupCard(
            title: "App Limits",
            subtitle: hasDailyLimits ? nil : "Limit or block specific apps.",
            showsDivider: hasDailyLimits,
            onAdd: presentAddDailyLimit
        ) {
            if hasDailyLimits {
                dailyLimitsList
            } else {
                limitsIdeasContent
            }
        }
    }

    // MARK: - Focus Schedules

    private var focusSchedulesSection: some View {
        LimitsGroupCard(
            title: "Focus Schedules",
            subtitle: hasFocusSchedules ? nil : "Block apps during set hours.",
            showsDivider: hasFocusSchedules,
            onAdd: { presentAddFocusSchedule() }
        ) {
            if hasFocusSchedules {
                focusSchedulesList
            } else {
                focusIdeasContent
            }
        }
    }

    // MARK: - Ideas Cards

    private var dailyLimitsList: some View {
        VStack(spacing: 0) {
            ForEach(Array(viewModel.dailyLimits.enumerated()), id: \.element.id) { index, limit in
                DailyLimitRow(limit: limit, style: .grouped, onTap: {
                    editingDailyLimit = limit
                }) {
                    viewModel.deleteDailyLimit(limit)
                }

                if index < viewModel.dailyLimits.count - 1 {
                    Divider()
                        .overlay(DSColors.divider.opacity(0.35))
                }
            }
        }
    }

    private var focusSchedulesList: some View {
        VStack(spacing: 0) {
            ForEach(Array(viewModel.focusSchedules.enumerated()), id: \.element.id) { index, schedule in
                FocusScheduleRow(schedule: schedule, style: .grouped, onTap: {
                    editingFocusSchedule = schedule
                }) {
                    viewModel.deleteFocusSchedule(schedule)
                }

                if index < viewModel.focusSchedules.count - 1 {
                    Divider()
                        .overlay(DSColors.divider.opacity(0.35))
                }
            }
        }
    }

    private var limitsIdeasContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ideas to get started")
                .font(DSTypography.caption)
                .foregroundStyle(DSColors.textSecondary)
                .padding(.leading, 4)

            LimitsSuggestionRow(
                systemImage: "brain",
                title: "End Brain Rot",
                subtitle: "30 min per day",
                action: presentAddDailyLimit
            )

            LimitsSuggestionRow(
                systemImage: "gamecontroller.fill",
                title: "Gaming Detox",
                subtitle: "45 min per day",
                action: presentAddDailyLimit
            )

            LimitsSuggestionRow(
                systemImage: "bolt.fill",
                title: "Productivity Boost",
                subtitle: "10 min per day",
                action: presentAddDailyLimit
            )
        }
    }

    private var focusIdeasContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ideas to get started")
                .font(DSTypography.caption)
                .foregroundStyle(DSColors.textSecondary)
                .padding(.leading, 4)

            LimitsSuggestionRow(
                systemImage: "briefcase.fill",
                title: "Deep Work",
                subtitle: "09:00 - 17:00",
                action: { presentAddFocusSchedule("Deep Focus") }
            )

            LimitsSuggestionRow(
                systemImage: "moon.stars.fill",
                title: "Wind Down",
                subtitle: "22:00 - 06:00",
                action: { presentAddFocusSchedule("Nighttime") }
            )

            LimitsSuggestionRow(
                systemImage: "sunrise.fill",
                title: "Happy Morning",
                subtitle: "06:00 - 09:00",
                action: { presentAddFocusSchedule("Wellness") }
            )
        }
    }

    // MARK: - Actions

    private func presentAddDailyLimit() {
        showAddDailyLimit = true
    }

    private func presentAddFocusSchedule(_ presetName: String? = nil) {
        focusSchedulePresetName = presetName
        showAddFocusSchedule = true
    }

}

// MARK: - Previews

#Preview("Edit Limits - Populated") {
    let factory = MockAppContainer()
    NavigationStack {
        EditLimitsView(viewModel: .preview(), factory: factory)
    }
    .preferredColorScheme(.dark)
}

#Preview("Edit Limits - Empty") {
    let factory = MockAppContainer()
    NavigationStack {
        EditLimitsView(viewModel: .emptyPreview(), factory: factory)
    }
    .preferredColorScheme(.dark)
}
