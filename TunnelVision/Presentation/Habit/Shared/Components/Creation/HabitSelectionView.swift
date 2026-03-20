import SwiftUI

struct HabitSelectionView: View {
    let factory: PresentationDependencyFactory
    var onSelect: ((HabitType) -> Void)?
    @State private var presentedType: HabitType?
    @State private var presentedSuggestionDraft: HabitDraft?

    init(
        factory: PresentationDependencyFactory,
        onSelect: ((HabitType) -> Void)? = nil
    ) {
        self.factory = factory
        self.onSelect = onSelect
    }

    var body: some View {
        NavigationStack {
            ScrollView { content }
                .navigationBarTitleDisplayMode(.inline)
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
                    presentedSuggestionDraft = HabitDraft(
                        name: "",
                        emoji: "🚶",
                        type: .track,
                        selectedDays: Set(1...7),
                        goalEnabled: true,
                        goalValue: 5_000,
                        goalUnit: "steps",
                        healthSync: HabitHealthSyncDraft(metric: .stepCount, isEnabled: true)
                    )
                }
            }

            Text("SUGGESTIONS")
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(.gray)
            SuggestionsCatalogView { draft in
                presentedSuggestionDraft = draft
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
    }

    private func select(_ type: HabitType) {
        onSelect?(type)
        presentedType = type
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
