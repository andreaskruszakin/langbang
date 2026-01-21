import SwiftUI

// MARK: - Habits Screen

/// Main habits view showing daily habits organized by Now/Upcoming/Completed sections.
/// Supports horizontal day paging and pull-to-refresh.
struct HabitsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm: HabitsViewModel
    let services: HabitServices
    let dependencies: AppDependencies
    
    // MARK: - Sheet States
    @State var showHabitSelection: Bool = false
    @State var showSuggestions: Bool = false
    @State var suggestionDraft: HabitDraft?
    @State var detailRoute: HabitDetailRoute?
    @State var editRoute: HabitEditRoute?
    @State var deleteConfirmItem: HabitInstance?
    @State var isDeleting: Bool = false
    @State var showPaywall: Bool = false
    @State var showReorderSheet: Bool = false
    
    // MARK: - Paging States
    @State var currentPageDate: Date?
    @State var isScrollingProgrammatically: Bool = false

    // MARK: - Body

    @MainActor
    init(services: HabitServices? = nil, dependencies: AppDependencies? = nil) {
        let deps = dependencies ?? AppDependencies()
        let resolved: HabitServices
        if let services {
            resolved = services
        } else {
            resolved = HabitServices.live(deps: deps)
        }
        _vm = StateObject(wrappedValue: HabitsViewModel(
            services: resolved,
            dependencies: deps,
            giftCardManager: deps.giftCardOfferManager
        ))
        self.services = resolved
        self.dependencies = deps
    }

    var body: some View {
        GeometryReader { outerGeo in
            if #available(iOS 17.0, *) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        calendarSection
                        dayPagerSection(geometry: outerGeo)
                    }
                }
                .scrollIndicators(.hidden, axes: .vertical)
                .refreshable { vm.refresh() }
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        calendarSection
                        dayPagerSection(geometry: outerGeo)
                    }
                }
                .refreshable { vm.refresh() }
            }
        }
        .onAppear { initializeScrollPosition() }
        .navigationBarBackButtonHidden(true)
        .navigationTitle(titleFor(vm.selectedDate))
        .toolbarTitleDisplayMode(.large)
        .toolbar { toolbarContent }
        .onAppear { vm.onAppear() }
        .habitsSheets(view: self)
        .deleteConfirmationAlert(view: self)
    }
    
    // MARK: - Calendar Section
    
    private var calendarSection: some View {
                    DayCalendarView(
                        selectedDate: Binding(
                            get: { vm.selectedDate },
                set: { handleDateSelection($0) }
                        ),
                        progressStore: vm.progressStore
                    )
    }
    
    // MARK: - Day Pager Section
    
    private func dayPagerSection(geometry outerGeo: GeometryProxy) -> some View {
        let calendarHeight: CGFloat = 80
        let minContentHeight = max(
            outerGeo.size.height - calendarHeight - outerGeo.safeAreaInsets.top - outerGeo.safeAreaInsets.bottom,
            300
        )
        
        if #available(iOS 17.0, *) {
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
        } else {
            return ScrollView(.horizontal, showsIndicators: false) {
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
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $currentPageDate)
            .onChange(of: currentPageDate) { _, newDate in
                handlePageChange(newDate)
            }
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
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button(action: { showReorderSheet = true }) {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 14, weight: .semibold))
            }
        }
        if #available(iOS 26.0, *) {
            ToolbarSpacer(placement: .topBarTrailing)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button(action: { handleAddHabitTap() }) {
                Image(systemName: "plus").fontWeight(.semibold)
            }
        }
    }
    
    // MARK: - Paywall Gated Actions
    
    /// Handles add habit tap with paywall check. Accessible to extensions.
    func handleAddHabitTap() {
        Task {
            let habitCount = await dependencies.subscriptionManager.fetchHabitCount()
            await MainActor.run {
                if dependencies.subscriptionManager.canCreateHabit(currentCount: habitCount) {
                    showHabitSelection = true
                } else {
                    showPaywall = true
                }
            }
        }
    }
    
    // MARK: - Event Handlers
    
    private func handleDateSelection(_ newDate: Date) {
        isScrollingProgrammatically = true
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            currentPageDate = newDate.tv_midnightUTC()
        }
        vm.onChangeDay(newDate)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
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
