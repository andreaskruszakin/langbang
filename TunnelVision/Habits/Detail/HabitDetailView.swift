import SwiftUI

// MARK: - Constants

private let habitDetailBackground = Color(red: 0.10588, green: 0.10588, blue: 0.1106)

// MARK: - HabitDetailView

struct HabitDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm: HabitDetailViewModel
    @State private var isEditing: Bool = false
    @State private var showDeleteConfirm: Bool = false
    @State private var deleteError: String?

    /// Initialize with just IDs (will fetch data)
    init(habitId: UUID, kind: HabitDetailViewModel.HabitKind, date: Date = Date()) {
        _vm = StateObject(wrappedValue: HabitDetailViewModel(habitId: habitId, kind: kind, date: date))
    }
    
    /// Initialize with cached HabitInstance for instant loading
    init(item: HabitInstance, date: Date = Date()) {
        let kind: HabitDetailViewModel.HabitKind = {
            switch item.type {
            case .schedule: return .schedule
            case .timer: return .timer
            case .track: return .track
            }
        }()
        let initialData = HabitDetailViewModel.InitialData(from: item)
        _vm = StateObject(wrappedValue: HabitDetailViewModel(
            habitId: item.id,
            kind: kind,
            date: date,
            initialData: initialData
        ))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if vm.isCompleted {
                        // Compact completed layout
                        completedHeader
                        
                        // Full progress bar (always 100%)
                        HabitProgressBar(
                            progress: 1.0,
                            startLabel: vm.windowStart,
                            endLabel: vm.windowEnd
                        )
                    } else {
                        // Normal layout
                        header

                        // Use only the native Gauge-based HabitProgressBar
                        HabitProgressBar(
                            progress: vm.progressFraction,
                            startLabel: vm.windowStart,
                            endLabel: vm.windowEnd
                        )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 24) // content padding; extra bottom space so content isn't tight above the pinned actions
            }
            .background(habitDetailBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .onAppear { vm.onAppear() }
            .onDisappear { vm.onDisappear() }
            // Pin the primary actions to the bottom, only when not a future day
            .safeAreaInset(edge: .bottom) {
                if !vm.isFutureDay {
                    VStack(spacing: 0) {
                        if vm.isCompleted {
                            // Undo button for completed habits
                            undoButton
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                        } else {
                            // Normal start/complete actions
                            HabitPrimaryActions(
                                kind: vm.kind,
                                isActive: vm.isActive,
                                onStart: { vm.start() },
                                onComplete: { vm.complete() },
                                onSecondary: { vm.secondaryAction() }
                            )
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }
                    }
                    // Removed container background to eliminate gray strip
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $isEditing, onDismiss: {
            vm.refreshAll()
        }) {
            EditHabitSheet(
                habitId: vm.habitId,
                kind: vm.kind,
                title: vm.title,
                emoji: vm.emoji,
                recurrenceDays: vm.recurrenceDays,
                showDeleteConfirm: $showDeleteConfirm,
                deleteError: $deleteError,
                onDeleted: {
                    isEditing = false
                    dismiss()
                },
                onSaved: {
                    isEditing = false
                }
            )
        }
        .alert("Delete Failed", isPresented: Binding(
            get: { deleteError != nil },
            set: { if !$0 { deleteError = nil } }
        )) {
            Button("OK") { deleteError = nil }
        } message: {
            Text(deleteError ?? "Unknown error")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                // Emoji
                if !vm.emoji.isEmpty {
                    Text(vm.emoji)
                        .font(.title)
                }
                
                // Title
                Text(vm.title)
                    .font(.title).bold()
                    .lineLimit(1)
                
                // Streak badge (white flame)
                if vm.streakCount > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 14))
                        Text("\(vm.streakCount)")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                }
            }
            
            // Summary line (e.g., "2/2 l · daily")
            Text(vm.summaryText.isEmpty ? vm.countdownText : vm.summaryText)
                .foregroundStyle(.gray)
        }
    }
    
    private var completedHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                // Emoji
                if !vm.emoji.isEmpty {
                    Text(vm.emoji)
                        .font(.title)
                }
                
                // Title with strikethrough in gray
                Text(vm.title)
                    .font(.title).bold()
                    .lineLimit(1)
                    .strikethrough(true, color: .gray)
                    .foregroundStyle(.gray)
                
                // Streak badge (white flame)
                if vm.streakCount > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 14))
                        Text("\(vm.streakCount)")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                }
            }
            
            // Summary line (e.g., "2/2 l · daily")
            Text(vm.summaryText.isEmpty ? "Completed" : vm.summaryText)
                .foregroundStyle(.gray)
        }
    }
    
    private var undoButton: some View {
        Button(action: { vm.undo() }) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.headline)
                Text("Undo")
                    .font(.headline)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.white.opacity(0.15))
            .foregroundStyle(.white)
            .clipShape(Capsule())
        }
        .padding(.bottom, 24)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .bold))
            }
        }
        ToolbarItem(placement: .principal) {
            Text(vm.title)
                .font(.headline)
                .lineLimit(1)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button(action: { isEditing = true }) {
                HStack(spacing: 6) {
                    Image(systemName: "pencil")
                        .font(.system(size: 12, weight: .medium)) // smaller icon
                    Text("Edit  ")
                        .font(.system(size: 14, weight: .medium))   // medium weight text
                }
            }
            .accessibilityLabel("Edit")
        }
    }
}

// MARK: - Edit Habit Sheet

/// Extracted sheet for editing a habit - loads all data from backend
private struct EditHabitSheet: View {
    let habitId: UUID
    let kind: HabitDetailViewModel.HabitKind
    let title: String
    let emoji: String
    let recurrenceDays: Set<Int>
    @Binding var showDeleteConfirm: Bool
    @Binding var deleteError: String?
    var onDeleted: () -> Void
    var onSaved: () -> Void

    @State private var vmEdit: HabitCreationViewModel?
    @State private var isLoading = true
    @State private var isDeleting = false
    @Environment(\.dismiss) private var dismiss
    
    private let service = HabitService(
        client: SupabaseManager.shared.client,
        getCurrentUserId: { SupabaseManager.shared.currentUser?.id }
    )

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    VStack(spacing: 16) {
                        ProgressView()
                        Text("Loading habit...")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192))
                } else if let vm = vmEdit {
                    HabitCreationView(
                        viewModel: vm,
                        onDeleteRequest: { showDeleteConfirm = true }
                    )
                    .onReceive(NotificationCenter.default.publisher(for: .habitUpdated)) { _ in
                        onSaved()
                    }
                } else {
                    // Error state - show minimal edit with available data
                    Text("Failed to load habit data")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Edit Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if isLoading {
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .fontWeight(.semibold)
                        }
                    }
                }
            }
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
    
    private func loadHabitData() async {
        do {
            let draft = try await service.loadHabitForEdit(id: habitId)
            await MainActor.run {
                vmEdit = HabitCreationViewModel(commandService: SupabaseHabitCommandService(), initial: draft)
                isLoading = false
            }
        } catch {
            #if DEBUG
            print("❌ [EditHabitSheet] Failed to load habit: \(error.localizedDescription)")
            #endif
            // Fallback: create draft with available data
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
                vmEdit = HabitCreationViewModel(commandService: SupabaseHabitCommandService(), initial: draft)
                isLoading = false
            }
        }
    }

    private func deleteHabit() {
        isDeleting = true
        Task {
            do {
                try await service.deleteHabit(id: habitId)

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

#Preview {
    HabitDetailView(habitId: UUID(), kind: .schedule)
}
