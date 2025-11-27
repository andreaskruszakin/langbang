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

    init(habitId: UUID, kind: HabitDetailViewModel.HabitKind, date: Date = Date()) {
        _vm = StateObject(wrappedValue: HabitDetailViewModel(habitId: habitId, kind: kind, date: date))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    HabitProgressBarSimple(
                        progress: vm.progressFraction,
                        startLabel: vm.windowStart,
                        endLabel: vm.windowEnd
                    )

                    // Only show actions for today and past days, not future
                    if !vm.isFutureDay {
                        HabitPrimaryActions(
                            kind: vm.kind,
                            isActive: vm.isActive,
                            onStart: { vm.start() },
                            onComplete: { vm.complete() },
                            onSecondary: { vm.secondaryAction() }
                        )
                        .padding(.top, 8)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
            .background(habitDetailBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .onAppear { vm.onAppear() }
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
            // Only show emoji if not empty
            if vm.emoji.isEmpty && vm.title.isEmpty {
                Text("Loading...")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(.secondary)
            } else {
                Text("\(vm.emoji) \(vm.title)")
                    .font(.system(size: 44, weight: .bold))
            }
            HStack(spacing: 6) {
                Image(systemName: "calendar")
                Text(vm.countdownText.isEmpty ? "—" : vm.countdownText)
            }
            .foregroundStyle(.gray)
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.backward")
            }
        }
        ToolbarItem(placement: .principal) {
            Text(vm.title)
                .font(.headline)
                .lineLimit(1)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button(action: {}) {
                Image(systemName: "camera.fill")
            }
            Button(action: { isEditing = true }) {
                Text("Edit")
            }
        }
    }
}

// MARK: - Simplified Progress Bar (no GeometryReader)

private struct HabitProgressBarSimple: View {
    let progress: Double
    let startLabel: String
    let endLabel: String

    private var trackWidth: CGFloat {
        UIScreen.main.bounds.width - 32 // Account for horizontal padding
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Progress track
            ZStack(alignment: .leading) {
                // Background track
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.gray.opacity(0.3))
                    .frame(height: 16)

                // Progress fill
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.gray.opacity(0.5))
                    .frame(width: max(1, trackWidth * progress), height: 16)
            }
            .frame(height: 16)
            .overlay(alignment: .leading) {
                // Marker at progress point
                Circle()
                    .fill(Color.white)
                    .frame(width: 10, height: 10)
                    .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
                    .offset(x: max(0, trackWidth * progress - 5))
                    .offset(y: -10)
            }

            // Labels
            HStack {
                Text(startLabel.isEmpty ? "—" : startLabel)
                    .foregroundStyle(.gray)
                Spacer()
                Text(endLabel.isEmpty ? "—" : endLabel)
                    .foregroundStyle(.gray)
            }
            .font(.footnote)
        }
    }
}

// MARK: - Edit Habit Sheet

/// Extracted sheet for editing a habit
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

    // Create view model once using StateObject - NOT in body!
    @StateObject private var vmEdit: HabitCreationViewModel
    @State private var isDeleting = false
    @Environment(\.dismiss) private var dismiss

    init(
        habitId: UUID,
        kind: HabitDetailViewModel.HabitKind,
        title: String,
        emoji: String,
        recurrenceDays: Set<Int>,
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
        self._showDeleteConfirm = showDeleteConfirm
        self._deleteError = deleteError
        self.onDeleted = onDeleted
        self.onSaved = onSaved

        // Create draft and view model in init, not in body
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

        let service = HabitService(
            client: SupabaseManager.shared.client,
            getCurrentUserId: { SupabaseManager.shared.currentUser?.id }
        )

        _vmEdit = StateObject(wrappedValue: HabitCreationViewModel(
            habitService: service,
            initial: draft
        ))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HabitCreationView(viewModel: vmEdit)
                    .onReceive(NotificationCenter.default.publisher(for: .habitUpdated)) { _ in
                        onSaved()
                    }

                deleteButton
            }
            .navigationTitle("Edit Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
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

    private var deleteButton: some View {
        Button(action: { showDeleteConfirm = true }) {
            HStack {
                if isDeleting {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .red))
                }
                Text(isDeleting ? "Deleting..." : "Delete Habit")
                    .font(.headline)
                    .foregroundStyle(.red)
            }
        }
        .buttonStyle(.plain)
        .disabled(isDeleting)
        .padding(.bottom, 12)
    }

    private func deleteHabit() {
        isDeleting = true
        Task {
            do {
                try await HabitService(
                    client: SupabaseManager.shared.client,
                    getCurrentUserId: { SupabaseManager.shared.currentUser?.id }
                ).deleteHabit(id: habitId)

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


