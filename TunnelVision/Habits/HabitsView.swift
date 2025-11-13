import SwiftUI

// MARK: - Habits Screen (Now / Upcoming / Completed)

struct HabitsView: View {
    @StateObject private var vm: HabitsViewModel
    @State private var showHabitSelection: Bool = false
    @State private var showHabitDetail: Bool = false
    @State private var detailHabitId: UUID? = nil
    @State private var detailKind: HabitDetailViewModel.HabitKind = .schedule
    @State private var detailDate: Date = Date()

    init(service: HabitsFeedService = SupabaseHabitsFeedService()) {
        _vm = StateObject(wrappedValue: HabitsViewModel(service: service))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    DayCalendarView(selectedDate: $vm.selectedDate, dailyStats: vm.dailyStats)
                        .onChange(of: vm.selectedDate) { _ in vm.onChangeDay(vm.selectedDate) }

                    inProgressSection(inProgressItems)

                    section(title: "Completed", items: vm.completedItems, kind: .completed)

                    if vm.isStale {
                        HStack(spacing: 6) {
                            Text("Not updating?").foregroundStyle(.gray)
                            Button("Refresh habits") { vm.refresh() }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
            .navigationTitle(titleFor(vm.selectedDate))
            .toolbarTitleDisplayMode(.large)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { addButton } }
            .onAppear { vm.onAppear() }
            .onDisappear { vm.stopRealtime() }
        }
        .sheet(isPresented: $showHabitSelection) {
            HabitSelectionView()
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showHabitDetail) {
            if let id = detailHabitId {
                HabitDetailView(habitId: id, kind: detailKind, date: detailDate)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    private var inProgressItems: [HabitInstance] {
        let now = vm.nowItems
        let upcomingSorted = vm.upcomingItems.sorted { (a, b) in
            let da = a.startAt ?? Date.distantFuture
            let db = b.startAt ?? Date.distantFuture
            return da < db
        }
        return now + upcomingSorted
    }

    @ViewBuilder private func inProgressSection(_ items: [HabitInstance]) -> some View {
        if !items.isEmpty {
            let nowIds: Set<UUID> = Set(vm.nowItems.map { $0.id })
            let isPastDay: Bool = {
                let cal = Date.tv_calendar
                return cal.compare(vm.selectedDate, to: Date(), toGranularity: .day) == .orderedAscending
            }()
            VStack(alignment: .leading, spacing: 12) {
                Text("In Progress").font(.title3).fontWeight(.semibold)
                    .padding(.horizontal, 16)
                ForEach(items) { item in
                    if nowIds.contains(item.id) {
                        HabitRowNowView(
                            item: item,
                            showNowHeader: true,
                            onTrackProgressCommit: { id, ratio in
                                vm.updateTrackProgress(habitId: id, ratio: ratio)
                            },
                            onComplete: { id in
                                vm.complete(habitId: id)
                            },
                            onOpenDetail: { openDetail(for: item) }
                        )
                        .padding(.horizontal, 16)
                        // Navigation handled inside HabitRowNowView on main card only
                    } else {
                        HabitRowUpcomingView(
                            item: item,
                            onStart: { id in
                                if isPastDay {
                                    vm.complete(habitId: id)
                                } else {
                                    vm.start(habitId: id)
                                }
                            },
                            onOpenDetail: { openDetail(for: item) },
                            isPastDay: isPastDay
                        )
                        .padding(.horizontal, 16)
                    }
                }
            }
        }
    }

    @ViewBuilder private func section(title: String, items: [HabitInstance], kind: HabitRowKind) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(.title3).fontWeight(.semibold)
                    .padding(.horizontal, 16)
                ForEach(items) { item in
                    if kind == .completed {
                        HabitRowCompletedView(item: item)
                            .padding(.horizontal, 16)
                            .contentShape(Rectangle())
                            .simultaneousGesture(TapGesture().onEnded { openDetail(for: item) })
                    } else if kind == .upcoming {
                        let isPastDay: Bool = {
                            let cal = Date.tv_calendar
                            return cal.compare(vm.selectedDate, to: Date(), toGranularity: .day) == .orderedAscending
                        }()
                        HabitRowUpcomingView(
                            item: item,
                            onStart: { id in
                                if isPastDay {
                                    vm.complete(habitId: id)
                                } else {
                                    vm.start(habitId: id)
                                }
                            },
                            onOpenDetail: { openDetail(for: item) },
                            isPastDay: isPastDay
                        )
                        .padding(.horizontal, 16)
                    } else {
                        HabitRowNowView(
                            item: item,
                            showNowHeader: kind == .now,
                            onTrackProgressCommit: { id, ratio in
                                vm.updateTrackProgress(habitId: id, ratio: ratio)
                            },
                            onComplete: { id in
                                vm.complete(habitId: id)
                            },
                            onOpenDetail: { openDetail(for: item) }
                        )
                        .padding(.horizontal, 16)
                        // Navigation handled inside HabitRowNowView on main card only
                    }
                }
            }
        }
    }

    private var addButton: some View {
        Button(action: { showHabitSelection = true }) {
            Image(systemName: "plus").fontWeight(.semibold)
        }
    }

    private func openDetail(for item: HabitInstance) {
        detailHabitId = item.id
        detailDate = vm.selectedDate
        switch item.type {
        case .schedule: detailKind = .schedule
        case .timer: detailKind = .timer
        case .track: detailKind = .track
        }
        showHabitDetail = true
    }

    private func titleFor(_ date: Date) -> String {
        let cal = Date.tv_calendar
        if cal.isDateInToday(date) { return "Today" }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        if cal.isDateInTomorrow(date) { return "Tomorrow" }
        let f = DateFormatter(); f.dateFormat = "MMM d"; return f.string(from: date)
    }
}

#Preview { HabitsView(service: MockHabitsFeedService()).preferredColorScheme(.dark) }
