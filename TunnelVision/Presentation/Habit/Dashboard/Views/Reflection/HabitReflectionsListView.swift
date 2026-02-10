import SwiftUI

private let reflectionsBackground = Color(red: 0.10588, green: 0.10588, blue: 0.1106)

struct HabitReflectionsListView: View {
    @Environment(\.dismiss) private var dismiss

    let factory: PresentationDependencyFactory
    let habit: HabitInstance

    @State private var vm: HabitReflectionsListViewModel
    @State private var showComposer = false
    @State private var selectedReflection: HabitReflectionSummary?

    init(factory: PresentationDependencyFactory, habit: HabitInstance) {
        self.factory = factory
        self.habit = habit
        _vm = State(initialValue: factory.habits.makeHabitReflectionsListViewModel(habit: habit))
    }

    var body: some View {
        ZStack(alignment: .top) {
            reflectionsBackground.ignoresSafeArea()
            TopAccentGlow(color: .purple, opacity: 0.15)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    heroSection

                    contentBody
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .refreshable {
                await vm.refresh()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .sheet(isPresented: $showComposer, onDismiss: {
            Task { await vm.refresh() }
        }) {
            NavigationStack {
                HabitReflectionDesignView(viewModel: factory.habits.makeHabitReflectionDesignViewModel(habit: habit))
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.hidden)
        }
        .sheet(item: $selectedReflection) { reflection in
            NavigationStack {
                HabitReflectionDetailView(
                    viewModel: factory.habits.makeHabitReflectionDetailViewModel(
                        habit: habit,
                        reflection: reflection
                    ),
                    onDeleted: {
                        selectedReflection = nil
                        Task { await vm.refresh() }
                    }
                )
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.hidden)
        }
        .task {
            await vm.onAppear()
        }
    }

    // MARK: - Hero Section

    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if !vm.habitEmoji.isEmpty {
                    Text(vm.habitEmoji).font(.title)
                }
                Text(vm.habitName)
                    .font(.title).bold()
                    .lineLimit(2)
                    .foregroundStyle(.white)
            }
            Text("Reflections")
                .font(.subheadline)
                .foregroundStyle(.gray)
        }
    }

    // MARK: - Content

    @ViewBuilder
    private var contentBody: some View {
        if vm.isLoading && vm.sections.isEmpty {
            ProgressView()
                .tint(.white)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 28)
        } else if let errorMessage = vm.errorMessage, vm.sections.isEmpty {
            Text(errorMessage)
                .font(.footnote.weight(.medium))
                .foregroundStyle(DSColors.error)
                .padding(.top, 8)
        } else if vm.sections.isEmpty {
            emptyState
        } else {
            ForEach(vm.sections) { section in
                sectionView(section)
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("No reflections yet")
                .font(.headline)
                .foregroundStyle(.white)
            Text("Tap New to capture how this goal went and use Go deeper for AI coaching.")
                .font(.subheadline)
                .foregroundStyle(DSColors.textTertiary)
                .lineSpacing(3)
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.05))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 1)
        }
    }

    // MARK: - Sections

    private func sectionView(_ section: HabitReflectionsListViewModel.Section) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(section.title.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(DSColors.textTertiary)
                .padding(.top, 8)

            VStack(spacing: 12) {
                ForEach(section.items) { item in
                    reflectionCard(item)
                }
            }
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(action: { dismiss() }) {
                Image(systemName: "chevron.down")
                    .font(.headline.weight(.semibold))
            }
            .accessibilityLabel("Close reflections")
        }

        ToolbarItem(placement: .topBarTrailing) {
            Button(action: { showComposer = true }) {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .medium))
                    Text("New  ")
                        .font(.system(size: 14, weight: .medium))
                }
            }
            .accessibilityLabel("New reflection")
        }
    }

    // MARK: - Reflection Card

    private func reflectionCard(_ item: HabitReflectionsListViewModel.Item) -> some View {
        Button {
            selectedReflection = item.summary
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                Text(item.headline)
                    .font(.system(.callout, weight: .medium))
                    .foregroundStyle(.white.opacity(0.8))
                    .lineSpacing(4)
                    .lineLimit(6)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(item.dateLabel)
                    .font(.caption)
                    .foregroundStyle(.gray)
            }
            .padding(16)
            .background {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(white: 0.12),
                                Color(white: 0.09),
                                Color(white: 0.07)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(.white.opacity(0.08), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }
}

#Preview("Habit Reflections List") {
    NavigationStack {
        HabitReflectionsListView(
            factory: MockAppContainer(),
            habit: HabitInstance(
                id: UUID(),
                visionGroupId: nil,
                name: "Get out of bed",
                emoji: "🌻",
                type: .track,
                startAt: nil,
                endAt: nil,
                progress: .reps(done: 1, total: 1),
                completed: true,
                friends: [],
                hasBeenStarted: false,
                recurrenceDays: Set(1...7)
            )
        )
    }
    .preferredColorScheme(.dark)
}
