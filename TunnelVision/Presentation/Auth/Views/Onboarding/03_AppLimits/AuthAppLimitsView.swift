import SwiftUI

struct AuthAppLimitsView: View {
    @Environment(AuthFlowManager.self) private var authManager

    private let factory: PresentationDependencyFactory

    @State private var viewModel: LimitsViewModel
    @State private var showAddDailyLimit = false
    @State private var shouldAdvanceAfterCreation = false
    @State private var hasLoaded = false

    init(factory: PresentationDependencyFactory) {
        self.factory = factory
        _viewModel = State(initialValue: factory.limits.makeLimitsViewModel())
    }

    private var hasDailyLimits: Bool {
        !viewModel.dailyLimits.isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                FluidAuroraBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        header
                        appLimitsCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 28)
                    .padding(.bottom, 180)
                }
                .scrollIndicators(.hidden)
            }
            .safeAreaInset(edge: .bottom) {
                footer
            }
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { authManager.continueOnboarding() }) {
                        Text("Skip")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.82))
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showAddDailyLimit) {
            AddDailyLimitSheet(viewModel: viewModel, factory: factory)
        }
        .task {
            guard !hasLoaded else { return }
            hasLoaded = true
            await viewModel.loadData()
        }
        .onChange(of: viewModel.dailyLimits.count) { oldValue, newValue in
            guard shouldAdvanceAfterCreation, newValue > oldValue else { return }
            shouldAdvanceAfterCreation = false
            authManager.continueOnboarding()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("App Blocking")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.58))

            Text("Which apps eat the\nmost of your time?")
                .font(.title.weight(.bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Text("We'll help you limit them.")
                .font(DSTypography.body)
                .foregroundStyle(.gray)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var appLimitsCard: some View {
        LimitsGroupCard(
            title: "App Limits",
            subtitle: hasDailyLimits ? nil : "Set your first daily limit.",
            showsDivider: hasDailyLimits,
            onAdd: presentAddDailyLimit
        ) {
            if hasDailyLimits {
                dailyLimitsList
            } else {
                limitsIdeasContent
            }
        }
        .environment(\.colorScheme, .dark)
    }

    private var dailyLimitsList: some View {
        VStack(spacing: 0) {
            ForEach(Array(viewModel.dailyLimits.enumerated()), id: \.element.id) { index, limit in
                DailyLimitRow(limit: limit, style: .grouped)

                if index < viewModel.dailyLimits.count - 1 {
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

    private var footer: some View {
        VStack(spacing: 12) {
            ActionButton(
                title: hasDailyLimits ? "Continue" : "Set App Limit",
                style: .primary,
                action: {
                    if hasDailyLimits {
                        authManager.continueOnboarding()
                    } else {
                        presentAddDailyLimit()
                    }
                }
            )
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .background(
            LinearGradient(
                colors: [
                    Color.black.opacity(0),
                    Color.black.opacity(0.22),
                    Color.black.opacity(0.46)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private func presentAddDailyLimit() {
        shouldAdvanceAfterCreation = true
        showAddDailyLimit = true
    }
}

#Preview {
    let factory = MockAppContainer()

    return AuthAppLimitsView(factory: factory)
        .withAppContainer(factory)
}
