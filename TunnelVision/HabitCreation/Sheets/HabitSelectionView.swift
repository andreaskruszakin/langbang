import SwiftUI

struct HabitSelectionView: View {
    var onSelect: ((HabitType) -> Void)?
    /// Called when user taps "Browse Suggestions" - parent should dismiss this sheet and show SuggestionsView
    var onOpenSuggestions: (() -> Void)?

    @State private var presentedType: HabitType?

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
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("SUGGESTIONS")
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(.gray)
            VStack(alignment: .leading, spacing: 8) {
                row(system: "sparkles", title: "Browse Suggestions", subtitle: "Popular habits to get you started") {
                    onOpenSuggestions?()
                }
            }
            
            Text("CREATE YOUR OWN")
                .font(.system(.footnote, weight: .medium))
                .foregroundStyle(.gray)
                .padding(.top, 8)
            VStack(alignment: .leading, spacing: 8) {
                row(system: "calendar.badge.clock", title: "Schedule Habit", subtitle: "e.g. Workout 7 AM to 8 AM") { select(.schedule) }
                row(system: "play.fill", title: "Timer Habit", subtitle: "e.g. Focus Session 25 minutes") { select(.timer) }
                row(system: "chart.bar.fill", title: "Tracking Habit", subtitle: "e.g. Drink 8 cups of water daily") { select(.track) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 32.0)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func row(system: String, title: String, subtitle: String, tap: @escaping () -> Void) -> some View {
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
            Image(systemName: "chevron.right")
                .font(.system(size: 14).weight(.semibold))
                .foregroundStyle(.gray)
                .frame(width: 14, height: 14)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .circular)
                .stroke(.quaternary)
        }
        // Removed extra clipShape here to avoid double-masking with glassEffect(in:)
        .modifier(CardGlassIfAvailable(cornerRadius: 16))
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .circular))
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
        let viewModel = HabitCreationViewModel(
            habitService: SupabaseManager.shared.habitsService,
            initial: HabitDraft(name: "", emoji: HabitDraft.randomEmoji(), type: type)
        )
        NavigationStack {
            HabitCreationView(viewModel: viewModel)
        }
    }
}

private struct CardGlassIfAvailable: ViewModifier {
    let cornerRadius: CGFloat
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(
                    .regular
                        .tint(Color.black.opacity(0.35)) // Apply subtle black tint
                        .interactive(),
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .circular)
                )
        } else {
            content
        }
    }
}

#Preview {
    HabitSelectionView { _ in }
        .preferredColorScheme(.dark)
}
