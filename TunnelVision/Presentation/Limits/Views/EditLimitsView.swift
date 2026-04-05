import SwiftUI
import FamilyControls

struct EditLimitsView: View {
    let viewModel: LimitsViewModel
    let factory: PresentationDependencyFactory

    @State private var showAddDailyLimit = false
    @State private var showAddFocusSchedule = false
    @State private var showBlockedAppPicker = false
    @State private var blockedAppSelection = FamilyActivitySelection()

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
                alwaysBlockedSection
            }
            .padding(.horizontal, DSSpacing.screenPadding)
            .padding(.top, 12)
            .padding(.bottom, 24)
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: viewModel.dailyLimits.map(\.id))
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: viewModel.focusSchedules.map(\.id))
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: viewModel.alwaysBlockedApps.map(\.id))
        }
        .scrollIndicators(.hidden)
        .navigationTitle("Limits")
        .navigationBarTitleDisplayMode(.large)
        .sheet(isPresented: $showAddDailyLimit) {
            AddDailyLimitSheet(viewModel: viewModel, factory: factory)
        }
        .sheet(isPresented: $showAddFocusSchedule) {
            AddFocusScheduleSheet(viewModel: viewModel)
        }
        .familyActivityPicker(isPresented: $showBlockedAppPicker, selection: $blockedAppSelection)
        .onChange(of: blockedAppSelection) { _, newSelection in
            addBlockedAppsFromSelection(newSelection)
        }
        .appBackground()
    }

    // MARK: - Daily Limits

    private var dailyLimitsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            LimitsSectionHeader(title: "Daily Limits", subtitle: "Set your first daily limit.") {
                showAddDailyLimit = true
            }

            if viewModel.dailyLimits.isEmpty {
                limitsIdeasCard
            } else {
                VStack(spacing: 1) {
                    ForEach(viewModel.dailyLimits) { limit in
                        DailyLimitRow(limit: limit) {
                            viewModel.deleteDailyLimit(limit)
                        }
                    }
                }
                .clipShape(.rect(cornerRadius: CardTokens.cornerRadius))
            }
        }
    }

    // MARK: - Focus Schedules

    private var focusSchedulesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            LimitsSectionHeader(title: "Focus Schedules", subtitle: "Block apps during set hours.") {
                showAddFocusSchedule = true
            }

            if viewModel.focusSchedules.isEmpty {
                focusIdeasCard
            } else {
                VStack(spacing: 8) {
                    ForEach(viewModel.focusSchedules) { schedule in
                        FocusScheduleRow(schedule: schedule) {
                            viewModel.deleteFocusSchedule(schedule)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Always Blocked

    private var alwaysBlockedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            LimitsSectionHeader(title: "Always Blocked", subtitle: "These apps are permanently blocked.") {
                showBlockedAppPicker = true
            }

            if viewModel.alwaysBlockedApps.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "nosign")
                        .font(.system(size: 28))
                        .foregroundStyle(DSColors.textTertiary)

                    Text("No blocked apps yet")
                        .font(DSTypography.bodySmall)
                        .foregroundStyle(DSColors.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .glassCard()
            } else {
                VStack(spacing: 1) {
                    ForEach(viewModel.alwaysBlockedApps) { app in
                        BlockedAppRow(app: app) {
                            viewModel.removeAlwaysBlockedApp(app)
                        }
                    }
                }
                .clipShape(.rect(cornerRadius: CardTokens.cornerRadius))
            }
        }
    }

    // MARK: - Always Blocked Selection Handler

    private func addBlockedAppsFromSelection(_ selection: FamilyActivitySelection) {
        let encoder = JSONEncoder()

        for token in selection.applicationTokens {
            guard let encoded = try? encoder.encode(token).base64EncodedString() else { continue }
            viewModel.addAlwaysBlockedApp(
                appName: "Blocked App",
                appTokens: [encoded],
                categoryTokens: []
            )
        }

        for token in selection.categoryTokens {
            guard let encoded = try? encoder.encode(token).base64EncodedString() else { continue }
            viewModel.addAlwaysBlockedApp(
                appName: "Blocked Category",
                appTokens: [],
                categoryTokens: [encoded]
            )
        }

        // Reset selection for next use
        blockedAppSelection = FamilyActivitySelection()
    }

    // MARK: - Ideas Cards

    private var limitsIdeasCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Ideas to get started")
                .font(DSTypography.caption)
                .foregroundStyle(DSColors.textSecondary)
                .padding(.leading, 4)

            ActionCard(
                emoji: "\u{1F9E0}",
                title: "End Brain Rot",
                subtitle: "30 min per day",
                action: { showAddDailyLimit = true }
            )

            ActionCard(
                emoji: "\u{1F3AE}",
                title: "Gaming Detox",
                subtitle: "45 min per day",
                action: { showAddDailyLimit = true }
            )

            ActionCard(
                emoji: "\u{26A1}",
                title: "Productivity Boost",
                subtitle: "10 min per day",
                action: { showAddDailyLimit = true }
            )
        }
    }

    private var focusIdeasCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Ideas to get started")
                .font(DSTypography.caption)
                .foregroundStyle(DSColors.textSecondary)
                .padding(.leading, 4)

            ActionCard(
                emoji: "\u{1F4BB}",
                title: "Deep Work",
                subtitle: "09:00 - 17:00",
                action: { showAddFocusSchedule = true }
            )

            ActionCard(
                emoji: "\u{1F319}",
                title: "Wind Down",
                subtitle: "22:00 - 06:00",
                action: { showAddFocusSchedule = true }
            )

            ActionCard(
                emoji: "\u{1F305}",
                title: "Happy Morning",
                subtitle: "06:00 - 09:00",
                action: { showAddFocusSchedule = true }
            )
        }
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
        EditLimitsView(viewModel: .preview(), factory: factory)
    }
    .preferredColorScheme(.dark)
}
