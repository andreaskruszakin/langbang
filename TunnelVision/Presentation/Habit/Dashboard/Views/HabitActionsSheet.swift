import SwiftUI

// MARK: - HabitActionsSheet

struct HabitActionsSheet: View {
    // MARK: - Environment
    
    @Environment(\.dismiss) private var dismiss
    
    // MARK: - State
    
    @State private var vm: HabitDetailViewModel
    @State private var showBreakSheet = false
    @State private var showDisableSheet = false
    @State private var showUndoConfirm = false
    @State private var showEarlyStartConfirm = false
    @State private var showEndEarlyConfirm = false
    @State private var earlyStartMessage: String = ""
    
    // MARK: - Callbacks
    
    private let onOpenDetail: () -> Void
    private let onEdit: () -> Void
    private let onDelete: () -> Void
    
    // MARK: - Init
    
    @MainActor
    init(
        factory: PresentationDependencyFactory,
        item: HabitInstance,
        date: Date,
        onOpenDetail: @escaping () -> Void,
        onEdit: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) {
        _vm = State(initialValue: factory.habits.makeHabitDetailViewModel(item: item, date: date))
        self.onOpenDetail = onOpenDetail
        self.onEdit = onEdit
        self.onDelete = onDelete
    }
    
    // MARK: - Body
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerTitle
            
            actionsList
                .padding(.top, 8)
            
            errorMessage
            
            Spacer(minLength: 0)
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .onAppear { vm.onAppear() }
        .onDisappear { vm.onDisappear() }
        .alert("Undo this action?", isPresented: $showUndoConfirm) {
            Button("Undo", role: .destructive) {
                vm.undo()
                dismiss()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text(vm.isSkipped ? "This will mark the habit as not skipped." : "This will mark the habit as not completed.")
        }
        .alert("Start now?", isPresented: $showEarlyStartConfirm) {
            Button("Yes") {
                vm.start()
                dismiss()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text(earlyStartMessage)
        }
        .alert("Complete early?", isPresented: $showEndEarlyConfirm) {
            Button("Complete early", role: .destructive) {
                vm.complete()
                dismiss()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This will complete the habit now and end the session early.")
        }
        .sheet(isPresented: $showBreakSheet) {
            TakeBreakSheet { minutes in
                vm.takeBreak(minutes: minutes)
                dismissAfterDelay()
            }
        }
        .sheet(isPresented: $showDisableSheet) {
            DisableHabitSheet(
                onDisableForDays: { days in
                    vm.disableForDays(days)
                    dismissAfterDelay()
                },
                onDisableIndefinitely: {
                    vm.disableIndefinitely()
                    dismissAfterDelay()
                }
            )
        }
    }
    
    // MARK: - Actions List
    
    // MARK: - Actions List
    
    private var actionsList: some View {
        let items = vm.actionItems
        return VStack(spacing: 0) {
            ForEach(items) { item in
                HabitActionRow(item: item) {
                    handleAction(item.id)
                }
                if item.id != items.last?.id {
                    Divider()
                        .background(Color.white.opacity(0.08))
                        .padding(.horizontal, 24)
                }
            }
        }
    }

    // MARK: - Header Title
    
    private var headerTitle: some View {
        Text("Actions")
            .font(.title2.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.top, 32)
            .padding(.horizontal, 24)
    }

    // MARK: - Error Message
    
    @ViewBuilder
    private var errorMessage: some View {
        if let error = vm.errorMessage {
            Text(error)
                .font(.footnote)
                .foregroundStyle(DSColors.error)
                .padding(.top, 12)
                .padding(.horizontal, 24)
        }
    }
    
    // MARK: - Action Handlers
    
    private func handleAction(_ action: HabitDetailViewModel.ActionID) {
        switch action {
        case .viewInsights:
            dismissThen(onOpenDetail)
        case .edit:
            dismissThen(onEdit)
        case .delete:
            dismissThen(onDelete)
        case .start:
            handleStartTap()
        case .complete:
            vm.complete()
            dismiss()
        case .takeBreak:
            showBreakSheet = true
        case .endBreak:
            vm.resumeFromBreak()
            dismiss()
        case .reset:
            vm.reset()
            dismiss()
        case .completeEarly:
            showEndEarlyConfirm = true
        case .disable:
            showDisableSheet = true
        case .undo:
            showUndoConfirm = true
        }
    }
    
    private func handleStartTap() {
        switch vm.determineStartAction() {
        case .startImmediately:
            vm.start()
            dismiss()
        case .confirmEarlyStart(let message):
            earlyStartMessage = message
            showEarlyStartConfirm = true
        }
    }
    
    private func dismissThen(_ work: @escaping () -> Void) {
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            work()
        }
    }
    
    private func dismissAfterDelay() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            dismiss()
        }
    }
}

// MARK: - Row

private struct HabitActionRow: View {
    // MARK: - Properties
    
    let item: HabitDetailViewModel.ActionItem
    let action: () -> Void
    
    // MARK: - Body
    
    var body: some View {
        Button(role: item.isDestructive ? .destructive : nil, action: action) {
            HStack(spacing: 12) {
                Image(systemName: item.systemImage)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(iconColor)
                    .frame(width: 28)
                
                Text(item.title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(titleColor)
                
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
    }
    
    private var titleColor: Color {
        item.isDestructive ? DSColors.error : .white
    }
    
    private var iconColor: Color {
        item.isDestructive ? DSColors.error : .white.opacity(0.5)
    }
}

// MARK: - Preview

#Preview("Habit Actions Sheet") {
    let factory = MockAppContainer()
    let item = PreviewHabitData.nowItems.first ?? HabitInstance(
        id: UUID(),
        visionGroupId: nil,
        name: "Read",
        emoji: "📚",
        type: .track,
        startAt: nil,
        endAt: nil,
        progress: .reps(done: 0, total: 3),
        completed: false,
        friends: [],
        hasBeenStarted: false,
        recurrenceDays: Set(1...7)
    )
    
    HabitActionsSheet(
        factory: factory,
        item: item,
        date: Date(),
        onOpenDetail: {},
        onEdit: {},
        onDelete: {}
    )
    .preferredColorScheme(.dark)
}
