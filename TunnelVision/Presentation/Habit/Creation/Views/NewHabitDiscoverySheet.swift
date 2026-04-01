import Observation
import SwiftUI

// Main discovery surface shown when the user taps the add button on the habits screen.
struct NewHabitDiscoverySheet: View {
    // MARK: - Dependencies

    @Environment(\.dismiss) private var dismiss
    private let factory: PresentationDependencyFactory
    private let currentHabitCount: Int?
    @State private var viewModel: NewHabitDiscoveryViewModel
    @State private var presentedDraft: HabitDraft?
    @State private var showPaywall = false
    @State private var isResolvingSelection = false

    // MARK: - Init

    init(factory: PresentationDependencyFactory, currentHabitCount: Int? = nil) {
        self.factory = factory
        self.currentHabitCount = currentHabitCount
        _viewModel = State(initialValue: factory.habits.makeNewHabitDiscoveryViewModel())
    }

    // MARK: - Body

    var body: some View {
        @Bindable var viewModel = viewModel

        NavigationStack {
            ZStack {
                DSColors.surfaceElevated.ignoresSafeArea()

                // The sheet body is intentionally split into section builders below.
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        if !viewModel.isSearching {
                            categoryRail(viewModel: viewModel)
                        }

                        if viewModel.isSearching {
                            smartAutofillSection(viewModel: viewModel)

                            if !viewModel.similarIdeaSuggestions.isEmpty {
                                similarIdeasSection(viewModel: viewModel)
                            }
                        } else {
                            if viewModel.selectedCategory == .popular {
                                popularFeedSection(viewModel: viewModel)
                            } else {
                                if !viewModel.featuredSuggestions.isEmpty {
                                    featuredSection(viewModel: viewModel)
                                }

                                rowsSection(viewModel: viewModel)
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .safeAreaPadding(.horizontal, DiscoveryMetrics.horizontalPadding)
                .safeAreaPadding(.top, 12)
                .safeAreaPadding(.bottom, 36)

                if isResolvingSelection {
                    Color.black.opacity(0.2)
                        .ignoresSafeArea()
                    ProgressView()
                        .tint(.white)
                        .controlSize(.large)
                }
            }
            .navigationTitle("New Habit")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $viewModel.searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Find or create custom habit"
            )
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .sheet(item: $presentedDraft) { draft in
            NavigationStack {
                HabitCreationView(
                    factory: factory,
                    draft: draft,
                    autoFocusName: draft.name.isEmpty,
                    onSaved: { _ in
                        presentedDraft = nil
                        dismiss()
                    }
                )
            }
            .presentationDetents([.fraction(1.0)])
            .presentationDragIndicator(.visible)
            .ignoresSafeArea(.container, edges: .top)
        }
        .fullScreenCover(isPresented: $showPaywall) {
            PaywallView(context: .habitLimit, factory: factory)
        }
    }

    // MARK: - Sections

    private func categoryRail(viewModel: NewHabitDiscoveryViewModel) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(viewModel.categories) { category in
                    let isSelected = category == viewModel.selectedCategory

                    Button {
                        viewModel.selectedCategory = category
                    } label: {
                        Text(category.rawValue)
                            .font(.subheadline)
                            .bold()
                            .foregroundStyle(isSelected ? .white : .white.opacity(0.74))
                            .padding(.horizontal, 18)
                            .frame(height: 44)
                            .background(
                                CategoryChipBackground(
                                    isSelected: isSelected
                                )
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .stroke(
                                        isSelected
                                            ? Color.white.opacity(0.12)
                                            : Color.white.opacity(0.06),
                                        lineWidth: 1
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    // Popular uses larger editorial cards while the other categories mix cards and rows.
    private func smartAutofillSection(viewModel: NewHabitDiscoveryViewModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(viewModel.smartAutofillOptions) { option in
                HabitDiscoverySuggestionRow(
                    title: option.title,
                    quote: nil,
                    emoji: option.emoji,
                    metrics: option.metrics,
                    accentColor: option.accentColor,
                    onAdd: {
                        attemptPresent(viewModel.makeDraft(for: option))
                    }
                )
            }
        }
    }

    private func similarIdeasSection(viewModel: NewHabitDiscoveryViewModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(viewModel.similarIdeaSuggestions) { suggestion in
                HabitDiscoverySuggestionRow(
                    title: suggestion.title,
                    quote: suggestion.quote,
                    emoji: viewModel.displayEmoji(for: suggestion),
                    metrics: viewModel.displayMetrics(for: suggestion),
                    accentColor: suggestion.category.accentColor,
                    onAdd: {
                        attemptPresent(viewModel.makeDraft(for: suggestion))
                    }
                )
            }
        }
    }

    private func featuredSection(viewModel: NewHabitDiscoveryViewModel) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(viewModel.featuredSuggestions.enumerated()), id: \.element.id) { index, suggestion in
                HabitDiscoveryQuoteCard(
                    categoryTitle: suggestion.category.rawValue,
                    emoji: viewModel.displayEmoji(for: suggestion),
                    title: suggestion.title,
                    quote: suggestion.quote ?? "",
                    author: suggestion.author,
                    accentColor: popularPalette(for: index).accent,
                    gradientColors: popularPalette(for: index).gradient,
                    showsCategoryLabel: false,
                    onAdd: {
                        attemptPresent(viewModel.makeDraft(for: suggestion))
                    }
                )
            }
        }
    }

    private func popularFeedSection(viewModel: NewHabitDiscoveryViewModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if viewModel.hasAnyResults {
                ForEach(Array(viewModel.filteredPopularSuggestions.enumerated()), id: \.element.id) { index, suggestion in
                    HabitDiscoveryQuoteCard(
                        categoryTitle: suggestion.category.rawValue,
                        emoji: viewModel.displayEmoji(for: suggestion),
                        title: suggestion.title,
                        quote: suggestion.quote ?? "",
                        author: suggestion.author,
                        accentColor: popularPalette(for: index).accent,
                        gradientColors: popularPalette(for: index).gradient,
                        showsCategoryLabel: false,
                        onAdd: {
                            attemptPresent(viewModel.makeDraft(for: suggestion))
                        }
                    )
                }
            } else {
                emptyState(viewModel: viewModel)
            }
        }
    }

    private func rowsSection(viewModel: NewHabitDiscoveryViewModel) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if viewModel.hasAnyResults {
                ForEach(viewModel.rowSuggestions) { suggestion in
                    HabitDiscoverySuggestionRow(
                        title: suggestion.title,
                        quote: suggestion.quote,
                        emoji: viewModel.displayEmoji(for: suggestion),
                        metrics: viewModel.displayMetrics(for: suggestion),
                        accentColor: suggestion.category.accentColor,
                        onAdd: {
                            attemptPresent(viewModel.makeDraft(for: suggestion))
                        }
                    )
                }
            } else {
                emptyState(viewModel: viewModel)
            }
        }
    }

    private func emptyState(viewModel: NewHabitDiscoveryViewModel) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("No exact matches")
                .font(.headline)
                .foregroundStyle(.white)

            Text("Try a different search or start with a custom habit and shape it yourself.")
                .font(.body)
                .foregroundStyle(.white.opacity(0.58))

            Button {
                attemptPresent(viewModel.makeCustomDraft())
            } label: {
                Text("Create custom habit")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 16)
                    .frame(height: 42)
                    .background(
                        Capsule(style: .continuous)
                            .fill(.white)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
    }

    // MARK: - Styling Helpers

    private func popularPalette(for index: Int) -> (gradient: [Color], accent: Color) {
        let palettes: [([Color], Color)] = [
            ([Color(red: 0.14, green: 0.24, blue: 0.23), Color(red: 0.10, green: 0.18, blue: 0.17)], Color(red: 0.78, green: 0.88, blue: 0.82)),
            ([Color(red: 0.16, green: 0.16, blue: 0.29), Color(red: 0.12, green: 0.12, blue: 0.22)], Color(red: 0.76, green: 0.78, blue: 0.98)),
            ([Color(red: 0.28, green: 0.16, blue: 0.17), Color(red: 0.22, green: 0.12, blue: 0.13)], Color(red: 0.98, green: 0.76, blue: 0.75)),
            ([Color(red: 0.23, green: 0.18, blue: 0.10), Color(red: 0.16, green: 0.12, blue: 0.07)], Color(red: 0.94, green: 0.84, blue: 0.62)),
            ([Color(red: 0.10, green: 0.24, blue: 0.28), Color(red: 0.07, green: 0.18, blue: 0.22)], Color(red: 0.69, green: 0.87, blue: 0.94)),
            ([Color(red: 0.22, green: 0.13, blue: 0.28), Color(red: 0.16, green: 0.10, blue: 0.21)], Color(red: 0.87, green: 0.72, blue: 0.96))
        ]

        return palettes[index % palettes.count]
    }

    private func attemptPresent(_ draft: HabitDraft) {
        let subscriptionManager = factory.system.subscriptionManager

        if let currentHabitCount {
            if subscriptionManager.canCreateHabit(currentCount: currentHabitCount) {
                presentedDraft = draft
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
                presentedDraft = draft
            } else {
                showPaywall = true
            }
        }
    }
}

private enum DiscoveryMetrics {
    static let horizontalPadding: CGFloat = 20
}

private struct CategoryChipBackground: View {
    let isSelected: Bool

    var body: some View {
        let shape = Capsule(style: .continuous)

        if #available(iOS 26.0, *) {
            shape
                .fill(isSelected ? Color.white.opacity(0.10) : Color.white.opacity(0.04))
                .glassEffect(.regular, in: shape)
        } else {
            shape
                .fill(isSelected ? Color.white.opacity(0.10) : Color.white.opacity(0.06))
                .background(.ultraThinMaterial, in: shape)
        }
    }
}

#Preview {
    NewHabitDiscoverySheet(factory: MockAppContainer())
}
