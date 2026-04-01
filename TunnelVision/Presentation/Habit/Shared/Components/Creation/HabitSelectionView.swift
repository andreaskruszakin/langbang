import SwiftUI

struct HabitSelectionView: View {
    let factory: PresentationDependencyFactory
    let currentHabitCount: Int?
    var onSelect: ((HabitType) -> Void)?
    @State private var presentedType: HabitType?
    @State private var presentedSuggestionDraft: HabitDraft?
    @State private var showPaywall = false
    @State private var isResolvingSelection = false

    init(
        factory: PresentationDependencyFactory,
        currentHabitCount: Int? = nil,
        onSelect: ((HabitType) -> Void)? = nil
    ) {
        self.factory = factory
        self.currentHabitCount = currentHabitCount
        self.onSelect = onSelect
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ScrollView { content }
                    .navigationBarTitleDisplayMode(.inline)

                if isResolvingSelection {
                    Color.black.opacity(0.2)
                        .ignoresSafeArea()
                    ProgressView()
                        .tint(.white)
                        .controlSize(.large)
                }
            }
        }
        .sheet(isPresented: Binding(
            get: { presentedType != nil },
            set: { newValue in if !newValue { presentedType = nil } }
        )) {
            if let type = presentedType {
                creationDestination(for: type)
                    .presentationDetents([.fraction(1.0)])
                    .ignoresSafeArea(.container, edges: .top)
                    .presentationDragIndicator(.visible)
            }
        }
        .sheet(item: $presentedSuggestionDraft) { draft in
            creationDestination(for: draft)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $showPaywall) {
            PaywallView(context: .habitLimit, factory: factory)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("CREATE YOUR OWN")
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(.gray)
            VStack(alignment: .leading, spacing: 8) {
                row(system: "chart.bar.fill", title: "Tracking Habit", subtitle: "e.g. Take vitamins daily") { select(.track) }
                row(system: "play.fill", title: "Timer Habit", subtitle: "e.g. Workout Session 30 minutes") { select(.timer) }
                row(system: "calendar.badge.clock", title: "Schedule Habit", subtitle: "e.g. Block socials 9 AM to 12 PM") { select(.schedule) }
                row(
                    system: "heart.fill",
                    title: "Health Sync Habit",
                    subtitle: "e.g. Walk 5,000 steps from Apple Health"
                ) {
                    attemptPresent(
                        HabitDraft(
                        name: "",
                        emoji: "🚶",
                        type: .track,
                        selectedDays: Set(1...7),
                        goalEnabled: true,
                        goalValue: 5_000,
                        goalUnit: "steps",
                        healthSync: HabitHealthSyncDraft(metric: .stepCount, isEnabled: true)
                    )
                    )
                }
            }

            Text("SUGGESTIONS")
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(.gray)
            SuggestionsCatalogView { draft in
                attemptPresent(draft)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 32.0)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func row(
        system: String,
        title: String,
        subtitle: String,
        isEnabled: Bool = true,
        showsChevron: Bool = true,
        tap: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: system)
                    .font(.system(size: 20))
                    .frame(width: 42, height: 42)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(.headline, weight: .medium))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.system(.footnote, weight: .medium))
                        .foregroundStyle(.gray)
                }
            }
            Spacer(minLength: 8)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14).weight(.semibold))
                    .foregroundStyle(.gray)
                    .frame(width: 14, height: 14)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .circular)
                .stroke(.quaternary)
        }
        // Removed extra clipShape here to avoid double-masking with glassEffect(in:)
        .glassCard(cornerRadius: 16, tint: CardTokens.glassTintStrong, style: .interactive)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .circular))
        .opacity(isEnabled ? 1 : 0.6)
        .allowsHitTesting(isEnabled)
        .onTapGesture {
            tap()
        }
        .accessibilityAddTraits(.isButton)
    }

    private func select(_ type: HabitType) {
        attemptPresent(type)
    }

    private func attemptPresent(_ type: HabitType) {
        let subscriptionManager = factory.system.subscriptionManager

        if let currentHabitCount {
            if subscriptionManager.canCreateHabit(currentCount: currentHabitCount) {
                onSelect?(type)
                presentedType = type
            } else {
                showPaywall = true
            }
            return
        }

        guard !isResolvingSelection else { return }
        isResolvingSelection = true

        Task { @MainActor in
            let habitCount = await subscriptionManager.fetchHabitCount()
            isResolvingSelection = false

            if subscriptionManager.canCreateHabit(currentCount: habitCount) {
                onSelect?(type)
                presentedType = type
            } else {
                showPaywall = true
            }
        }
    }

    private func attemptPresent(_ draft: HabitDraft) {
        let subscriptionManager = factory.system.subscriptionManager

        if let currentHabitCount {
            if subscriptionManager.canCreateHabit(currentCount: currentHabitCount) {
                presentedSuggestionDraft = draft
            } else {
                showPaywall = true
            }
            return
        }

        guard !isResolvingSelection else { return }
        isResolvingSelection = true

        Task { @MainActor in
            let habitCount = await subscriptionManager.fetchHabitCount()
            isResolvingSelection = false

            if subscriptionManager.canCreateHabit(currentCount: habitCount) {
                presentedSuggestionDraft = draft
            } else {
                showPaywall = true
            }
        }
    }

    @ViewBuilder
    private func creationDestination(for type: HabitType) -> some View {
        NavigationStack {
            HabitCreationView(
                factory: factory,
                draft: HabitDraft(name: "", emoji: HabitDraft.randomEmoji(), type: type),
                autoFocusName: true
            )
        }
    }

    @ViewBuilder
    private func creationDestination(for draft: HabitDraft) -> some View {
        NavigationStack {
            HabitCreationView(
                factory: factory,
                draft: draft,
                autoFocusName: true
            )
        }
    }
}

#Preview {
    let factory = MockAppContainer()
    HabitSelectionView(factory: factory) { _ in }
        .preferredColorScheme(.dark)
}
