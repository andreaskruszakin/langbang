import SwiftUI

// MARK: - Habits Screen

/// Main habits view showing daily habits organized by Now/Upcoming/Completed sections.
/// Supports horizontal day paging and pull-to-refresh.
struct HabitsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var vm: HabitsViewModel
    let factory: PresentationDependencyFactory
    
    // MARK: - Sheet States
    @State var showHabitSelection: Bool = false
    @State var actionsRoute: HabitActionsRoute?
    @State var detailRoute: HabitDetailRoute?
    @State var reflectionsRoute: HabitReflectionsRoute?
    @State var editRoute: HabitEditRoute?
    @State var deleteConfirmItem: HabitInstance?
    @State var isDeleting: Bool = false
    @State var showPaywall: Bool = false
    @State var paywallContext: PaywallContext = .habitLimit
    @State var showReorderSheet: Bool = false
    @State var disabledAlert: HabitsViewModel.DisabledHabitInfo?
    
    // MARK: - Paging States
    @State private var currentPageDate: Date?
    @State private var isScrollingProgrammatically: Bool = false

    // MARK: - Body

    @MainActor
    init(factory: PresentationDependencyFactory) {
        self.factory = factory
        _vm = State(initialValue: factory.habits.makeHabitsViewModel())
    }

    var body: some View {
        GeometryReader { outerGeo in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    calendarSection
                    dayPagerSection(geometry: outerGeo)
                }
            }
            .scrollIndicators(.hidden, axes: .vertical)
            .refreshable { vm.refresh() }
        }
        .onAppear { initializeScrollPosition() }
        .navigationBarBackButtonHidden(true)
        .navigationTitle(titleFor(vm.selectedDate))
        .toolbarTitleDisplayMode(.large)
        .toolbar { toolbarContent }
        .task { await vm.onAppear() }
        .habitsSheets(view: self)
        .deleteConfirmationAlert(view: self)
        .alert(
            disabledAlert?.title ?? "",
            isPresented: Binding(
                get: { disabledAlert != nil },
                set: { if !$0 { disabledAlert = nil } }
            ),
            presenting: disabledAlert
        ) { info in
            Button("Enable") { vm.enableDisabledHabit(habitId: info.id) }
            Button("Dismiss", role: .cancel) {}
        } message: { info in
            Text(info.message)
        }
    }
    
    // MARK: - Calendar Section
    
    private var calendarSection: some View {
                    DayCalendarView(
                        selectedDate: Binding(
                            get: { vm.selectedDate },
                set: { handleDateSelection($0) }
                        ),
                        progressStore: vm._progressStore
                    )
    }

    // MARK: - Day Pager Section
    
    private func dayPagerSection(geometry outerGeo: GeometryProxy) -> some View {
        let calendarHeight: CGFloat = 80
        let minContentHeight = max(
            outerGeo.size.height - calendarHeight - outerGeo.safeAreaInsets.top - outerGeo.safeAreaInsets.bottom,
            300
        )
        
        return ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(pageableDates, id: \.self) { date in
                    dayContent(for: date)
                        .frame(width: outerGeo.size.width, alignment: .top)
                        .frame(minHeight: minContentHeight)
                        .contentShape(Rectangle())
                        .id(date)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden, axes: .horizontal)
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $currentPageDate)
        .onChange(of: currentPageDate) { _, newDate in
            handlePageChange(newDate)
        }
    }
    
    // MARK: - Toolbar
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(action: { dismiss() }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .semibold))
            }
            .accessibilityLabel("Back")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button(action: { showReorderSheet = true }) {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 14, weight: .semibold))
            }
            .accessibilityLabel("Reorder habits")
        }
        if #available(iOS 26.0, *) {
            ToolbarSpacer(placement: .topBarTrailing)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button(action: { handleAddHabitTap() }) {
                Image(systemName: "plus").fontWeight(.semibold)
            }
            .accessibilityLabel("New habit")
        }
    }
    
    // MARK: - Paywall Gated Actions
    
    /// Opens habit discovery immediately; premium gating happens after selection.
    func handleAddHabitTap() {
        showHabitSelection = true
    }
    
    // MARK: - Event Handlers
    
    private func handleDateSelection(_ newDate: Date) {
        if Date.tv_calendar.isDate(newDate, inSameDayAs: vm.selectedDate) {
            let normalized = newDate.tv_midnightUTC()
            if currentPageDate != normalized {
                currentPageDate = normalized
            }
            return
        }
        isScrollingProgrammatically = true
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            currentPageDate = newDate.tv_midnightUTC()
        }
        vm.onChangeDay(newDate)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.4))
            isScrollingProgrammatically = false
        }
    }
    
    private func handlePageChange(_ newDate: Date?) {
        guard !isScrollingProgrammatically, let newDate else { return }
        if !Date.tv_calendar.isDate(newDate, inSameDayAs: vm.selectedDate) {
            vm.onChangeDay(newDate)
        }
    }
    
    private func initializeScrollPosition() {
        if currentPageDate == nil {
            currentPageDate = vm.selectedDate.tv_midnightUTC()
        }
    }
    
    // MARK: - Accessors for Extensions
    
    var viewModel: HabitsViewModel { vm }
}

// MARK: - Previews

#Preview("Empty State") {
    NavigationStack { HabitsPreviewEmpty() }
        .preferredColorScheme(.dark)
}

#Preview("With Habits") {
    NavigationStack { HabitsPreviewPopulated() }
        .preferredColorScheme(.dark)
}
