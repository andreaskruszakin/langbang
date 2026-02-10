import SwiftUI

// MARK: - EditHabitSheet

/// Sheet for editing a habit - loads all data from backend
struct EditHabitSheet: View {
    let habitId: UUID
    let kind: HabitDetailViewModel.HabitKind
    let title: String
    let emoji: String
    let recurrenceDays: Set<Int>
    let isSharedHabit: Bool
    private let factory: PresentationDependencyFactory
    @Binding var showDeleteConfirm: Bool
    @Binding var deleteError: String?
    var onDeleted: () -> Void
    var onSaved: () -> Void

    @State private var draft: HabitDraft?
    @State private var isLoading = true
    @State private var isDeleting = false
    @Environment(\.dismiss) private var dismiss
    init(
        habitId: UUID,
        kind: HabitDetailViewModel.HabitKind,
        title: String,
        emoji: String,
        recurrenceDays: Set<Int>,
        isSharedHabit: Bool = false,
        factory: PresentationDependencyFactory,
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
        self.isSharedHabit = isSharedHabit
        self.factory = factory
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
                } else if let draft = draft {
                    editView(draft: draft)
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
        .confirmationDialog(deleteConfirmationTitle, isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete Habit", role: .destructive) {
                deleteHabit()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text(deleteConfirmationMessage)
        }
    }
    
    // MARK: - Subviews
    
    private var loadingView: some View {
        LoadingView(message: "Loading habit...")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192))
    }
    
    private func editView(draft: HabitDraft) -> some View {
        HabitCreationView(
            factory: factory,
            draft: draft,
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

    private var deleteConfirmationTitle: String {
        isSharedHabit ? "Delete this shared habit?" : "Delete this habit?"
    }

    private var deleteConfirmationMessage: String {
        if isSharedHabit {
            return "Delete this shared habit for both of you? This will permanently delete the habit and all its progress. This action cannot be undone."
        }
        return "This will permanently delete this habit and all its progress. This action cannot be undone."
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
            let habitDraft = try await factory.habits.loadHabitDraft(id: habitId)
            await MainActor.run {
                self.draft = habitDraft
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
        let fallbackDraft = HabitDraft(
            existingHabitId: habitId,
            name: title,
            emoji: emoji,
            type: habitType,
            selectedDays: recurrenceDays,
            reminderOn: false
        )
        await MainActor.run {
            self.draft = fallbackDraft
            isLoading = false
        }
    }

    // MARK: - Actions
    
    private func deleteHabit() {
        isDeleting = true
        Task {
            do {
                // We'll use a temporary VM to handle deletion logic if possible, 
                // but since we need the mutation service and it's not exposed, 
                // we should have a factory method for deletion or use the facade via a protocol.
                // For now, I'll add deleteHabit to HabitViewModelFactory.
                try await factory.habits.deleteHabit(id: habitId)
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
    let factory = MockAppContainer()
    EditHabitSheet(
        habitId: UUID(),
        kind: .track,
        title: "Exercise",
        emoji: "🏃",
        recurrenceDays: [1, 2, 3, 4, 5],
        factory: factory,
        showDeleteConfirm: .constant(false),
        deleteError: .constant(nil),
        onDeleted: {},
        onSaved: {}
    )
}
