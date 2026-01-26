import SwiftUI

// MARK: - EditHabitSheet

/// Sheet for editing a habit - loads all data from backend
struct EditHabitSheet: View {
    let habitId: UUID
    let kind: HabitDetailViewModel.HabitKind
    let title: String
    let emoji: String
    let recurrenceDays: Set<Int>
    private let dependencies: AppDependencies
    @Binding var showDeleteConfirm: Bool
    @Binding var deleteError: String?
    var onDeleted: () -> Void
    var onSaved: () -> Void

    @State private var vmEdit: HabitCreationViewModel?
    @State private var isLoading = true
    @State private var isDeleting = false
    @Environment(\.dismiss) private var dismiss
    init(
        habitId: UUID,
        kind: HabitDetailViewModel.HabitKind,
        title: String,
        emoji: String,
        recurrenceDays: Set<Int>,
        dependencies: AppDependencies,
        showDeleteConfirm: Binding<Bool>,
        deleteError: Binding<String?>,
        onDeleted: @escaping () -> Void,
        onSaved: @escaping () -> Void
    ) {
        self.habitId = habitId
        self.kind = kind
        self.title = title
        self.emoji = emoji
        self.recurrenceDays = recurrenceDays
        self.dependencies = dependencies
        self._showDeleteConfirm = showDeleteConfirm
        self._deleteError = deleteError
        self.onDeleted = onDeleted
        self.onSaved = onSaved
        
    }

    // MARK: - Body
    
    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    loadingView
                } else if let vm = vmEdit {
                    editView(vm: vm)
                } else {
                    errorView
                }
            }
            .navigationTitle("Edit Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .task {
            await loadHabitData()
        }
        .confirmationDialog("Delete this habit?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete Habit", role: .destructive) {
                deleteHabit()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This will permanently delete this habit and all its progress. This action cannot be undone.")
        }
    }
    
    // MARK: - Subviews
    
    private var loadingView: some View {
        LoadingView(message: "Loading habit...")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192))
    }
    
    private func editView(vm: HabitCreationViewModel) -> some View {
        HabitCreationView(
            viewModel: vm,
            dependencies: dependencies,
            onDeleteRequest: { showDeleteConfirm = true }
        )
        .onReceive(NotificationCenter.default.publisher(for: .habitUpdated)) { _ in
            onSaved()
        }
    }
    
    private var errorView: some View {
        Text("Failed to load habit data")
            .foregroundStyle(.secondary)
    }
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            if isLoading {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .fontWeight(.semibold)
                }
            }
        }
    }
    
    // MARK: - Data Loading
    
    private func loadHabitData() async {
        do {
            let draft = try await dependencies.habitDraftService.loadHabitForEdit(id: habitId)
            await MainActor.run {
                vmEdit = HabitCreationViewModel(
                    dependencies: dependencies,
                    habitMutationService: dependencies.habitMutationService,
                    initial: draft
                )
                isLoading = false
            }
        } catch {
            #if DEBUG
            print("❌ [EditHabitSheet] Failed to load habit: \(error.localizedDescription)")
            #endif
            await createFallbackDraft()
        }
    }
    
    private func createFallbackDraft() async {
        let habitType: HabitType = {
            switch kind {
            case .schedule: return .schedule
            case .timer: return .timer
            case .track: return .track
            }
        }()
        let draft = HabitDraft(
            existingHabitId: habitId,
            name: title,
            emoji: emoji,
            type: habitType,
            selectedDays: recurrenceDays,
            reminderOn: false
        )
        await MainActor.run {
            vmEdit = HabitCreationViewModel(
                dependencies: dependencies,
                habitMutationService: dependencies.habitMutationService,
                initial: draft
            )
            isLoading = false
        }
    }

    // MARK: - Actions
    
    private func deleteHabit() {
        isDeleting = true
        Task {
            do {
                try await dependencies.habitMutationService.deleteHabit(id: habitId)
                await MainActor.run {
                    NotificationCenter.default.post(name: .habitDeleted, object: habitId)
                    NotificationsManager.cancelForHabit(identifier: habitId.uuidString)
                    onDeleted()
                }
            } catch {
                await MainActor.run {
                    isDeleting = false
                    deleteError = error.localizedDescription
                }
            }
        }
    }
}

// MARK: - Preview

#Preview {
    EditHabitSheet(
        habitId: UUID(),
        kind: .schedule,
        title: "Test Habit",
        emoji: "🔥",
        recurrenceDays: [1, 2, 3, 4, 5],
        dependencies: AppDependencies(),
        showDeleteConfirm: .constant(false),
        deleteError: .constant(nil),
        onDeleted: {},
        onSaved: {}
    )
}
