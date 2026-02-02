import SwiftUI

struct HabitSelectionView: View {
    let factory: PresentationDependencyFactory
    var onSelect: ((HabitType) -> Void)?
    /// Called when user taps "Browse Suggestions" - parent should dismiss this sheet and show SuggestionsView
    var onOpenSuggestions: (() -> Void)?
    /// Called when user taps "Get inspired" - parent should dismiss this sheet and show HabitInspirationView
    var onOpenInspiration: (() -> Void)?

    @State private var vm: HabitSelectionViewModel
    @State private var presentedType: HabitType?

    init(
        factory: PresentationDependencyFactory,
        onSelect: ((HabitType) -> Void)? = nil,
        onOpenSuggestions: (() -> Void)? = nil,
        onOpenInspiration: (() -> Void)? = nil
    ) {
        self.factory = factory
        self.onSelect = onSelect
        self.onOpenSuggestions = onOpenSuggestions
        self.onOpenInspiration = onOpenInspiration
        _vm = State(initialValue: factory.habits.makeHabitSelectionViewModel())
    }

    private enum InspirationRowState {
        case hidden
        case enabled
        case disabled(String)
    }

    private var inspirationRowState: InspirationRowState {
        switch vm.aiAvailability {
        case .available:
            return .enabled
        case .notEnabled:
            return .disabled("Turn on Apple Intelligence in Settings")
        case .modelNotReady:
            return .disabled("Apple Intelligence is getting ready")
        case .notSupported:
            return .hidden
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView { content }
                .scrollDisabled(true)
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
        .task {
            vm.updateAvailability()
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("SUGGESTIONS")
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(.gray)
            VStack(alignment: .leading, spacing: 8) {
                switch inspirationRowState {
                case .enabled:
                    row(system: "wand.and.stars", title: "Get inspired", subtitle: "Use Apple Intelligence for habit ideas") {
                        onOpenInspiration?()
                    }
                case .disabled(let subtitle):
                    row(system: "wand.and.stars", title: "Get inspired", subtitle: subtitle, isEnabled: false, showsChevron: false) { }
                case .hidden:
                    EmptyView()
                }
                row(system: "sparkles", title: "Browse Suggestions", subtitle: "Popular habits to get you started") {
                    onOpenSuggestions?()
                }
            }
            
            Text("CREATE YOUR OWN")
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(.gray)
                .padding(.top, 8)
            VStack(alignment: .leading, spacing: 8) {
                row(system: "chart.bar.fill", title: "Tracking Habit", subtitle: "e.g. Take vitamins daily") { select(.track) }
                row(system: "play.fill", title: "Timer Habit", subtitle: "e.g. Workout Session 30 minutes") { select(.timer) }
                row(system: "calendar.badge.clock", title: "Schedule Habit", subtitle: "e.g. Block socials 9 AM to 12 PM") { select(.schedule) }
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
}

#Preview {
    let factory = MockAppContainer()
    HabitSelectionView(factory: factory) { _ in }
        .preferredColorScheme(.dark)
}
