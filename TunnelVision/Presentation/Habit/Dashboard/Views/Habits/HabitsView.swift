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
    @State var showSuggestions: Bool = false
    @State var showInspiration: Bool = false
    @State var suggestionDraft: HabitDraft?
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
            if #available(iOS 17.0, *) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        offlineStatusBanner
                        calendarSection
                        dayPagerSection(geometry: outerGeo)
                    }
                }
                .scrollIndicators(.hidden, axes: .vertical)
                .refreshable { vm.refresh() }
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        offlineStatusBanner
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
        .task { await vm.onAppear() }
        .habitsSheets(view: self)
        .deleteConfirmationAlert(view: self)
        .alert(item: $disabledAlert) { info in
            Alert(
                title: Text(info.title),
                message: Text(info.message),
                primaryButton: .default(Text("Enable")) { vm.enableDisabledHabit(habitId: info.id) },
                secondaryButton: .cancel(Text("Dismiss"))
            )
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

    // MARK: - Offline Banner

    var pendingMutationCount: Int {
        0 // TODO: Connect to OfflineMutationManager monitor if needed
    }

    var isOffline: Bool {
        false // Will be handled by global banner if necessary
    }

    @ViewBuilder
    private var offlineStatusBanner: some View {
        if isOffline || pendingMutationCount > 0 {
            HStack(spacing: 10) {
                Image(systemName: isOffline ? "wifi.slash" : "arrow.triangle.2.circlepath")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.gray)

                VStack(alignment: .leading, spacing: 2) {
                    Text(isOffline ? "Offline" : "Syncing changes")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white)
                    Text(offlineDetailText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)

                if pendingMutationCount > 0 {
                    Text("\(pendingMutationCount)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.12))
                        )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .glassCard(cornerRadius: 14, tint: Color(red: 0.47, green: 0.47, blue: 0.5).opacity(0.16))
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 4)
        }
    }

    private var offlineDetailText: String {
        if isOffline {
            return pendingMutationCount > 0 ? "Changes will sync when you're back online." : "You can keep working offline."
        }
        return "Queued changes will sync shortly."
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
            switch await vm.addHabitGate() {
            case .selection:
                showHabitSelection = true
            case .paywall:
                paywallContext = .habitLimit
                showPaywall = true
            }
        }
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
