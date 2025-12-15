import SwiftUI
import FamilyControls
import ManagedSettings

/// Sheet for creating or editing a Vision with name suggestions and emoji picker.
struct VisionPickerSheet: View {
    @StateObject private var viewModel: VisionPickerViewModel
    private let onSave: (UUID, String, String) -> Void
    private let onDelete: (() -> Void)?
    private let currentHabitName: String?
    
    @Environment(\.dismiss) private var dismiss
    @State private var isEmojiFirstResponder = false
    @State private var isNameFieldFocused = false
    @State private var showAppPickerSheet = false
    @State private var appSelection = FamilyActivitySelection()
    @FocusState private var nameFieldFocus: Bool

    init(
        mode: VisionPickerViewModel.Mode,
        initialName: String,
        initialEmoji: String,
        userId: UUID?,
        service: VisionManaging,
        currentHabitName: String? = nil,
        onSave: @escaping (UUID, String, String) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        _viewModel = StateObject(
            wrappedValue: VisionPickerViewModel(
                mode: mode,
                initialName: initialName,
                initialEmoji: initialEmoji,
                userId: userId,
                service: service
            )
        )
        self.currentHabitName = currentHabitName
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Name input + suggestions grouped with tighter spacing
                    VStack(alignment: .leading, spacing: 8) {
                        nameInputSection
                        
                        // Suggestions bar underneath name input when focused
                        if nameFieldFocus {
                            VisionSuggestionsBar(query: viewModel.name) { selected in
                                viewModel.name = selected.name
                                viewModel.emoji = selected.emoji
                                nameFieldFocus = false
                            }
                            .padding(.horizontal, -16) // Extend to edges
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.9)),
                                    removal: .move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.95))
                                )
                            )
                        }
                        
                        // Helper text
                        VisionHelperText()
                    }

                    placeholderAppsCard
                    informationText
                    actionButtons
                    deleteButton
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.immediately)
            .onTapGesture { dismissKeyboard() }
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: nameFieldFocus)
            .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192).ignoresSafeArea())
            .navigationTitle("") // removed visible title
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showAppPickerSheet) {
            VisionAppPickerSheet(
                selection: $appSelection,
                visionName: viewModel.name.isEmpty ? "this vision" : viewModel.name,
                visionId: viewModel.currentVisionId,
                currentHabitName: currentHabitName,
                onSave: { /* Selection is already bound */ }
            )
        }
        .alert("Unable to Save", isPresented: errorBinding) {
            Button("OK", role: .cancel) { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .onAppear {
            // Auto-focus the vision name only when it's empty (creating a new vision)
            if viewModel.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                DispatchQueue.main.async {
                    nameFieldFocus = true
                }
            }
        }
        .task {
            // Load existing app blocks when editing a vision
            if case .edit(let visionId) = viewModel.mode {
                await loadExistingBlocks(visionId: visionId)
            }
        }
        // Reload app blocks when vision changes (via Switch menu)
        .onChange(of: viewModel.currentVisionId) { _, newVisionId in
            Task {
                if let visionId = newVisionId {
                    await loadExistingBlocks(visionId: visionId)
                } else {
                    // Creating new vision - clear selection
                    appSelection = FamilyActivitySelection()
                }
            }
        }
        .confirmationDialog(
            "Delete \(viewModel.name.isEmpty ? "Vision" : viewModel.name)?",
            isPresented: $viewModel.showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                Task {
                    await viewModel.deleteVision()
                    onDelete?()
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }
    
    // MARK: - Toolbar
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down").fontWeight(.semibold)
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            VisionPickerMenu(
                selectedVision: $viewModel.selectedVision,
                placeholderText: "Switch",
                onSelectVision: { _ in },
                onCreateNewVision: { viewModel.beginCreateNewVision() }
            )
        }
    }
    
    // MARK: - Name Input
    
    private var nameInputSection: some View {
        HStack(spacing: 0) {
            emojiButton
            
            TextField("Name", text: $viewModel.name)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(.white)
                .focused($nameFieldFocus)
                .padding()
                .frame(height: 40)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.clear.glassTint()
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        )
    }
    
    private var emojiButton: some View {
        Button { isEmojiFirstResponder = true } label: {
            Text(viewModel.emoji)
                .font(.system(.title))
                .foregroundStyle(.primary)
                .accessibilityLabel("Vision emoji")
        }
        .buttonStyle(.plain)
        .background(
            EmojiKeyboardTextField(
                capturedEmoji: Binding<String?>(
                    get: { viewModel.emoji },
                    set: { if let e = $0, !e.isEmpty { viewModel.emoji = e } }
                ),
                isFirstResponder: $isEmojiFirstResponder
            )
            .frame(width: 0, height: 0)
            .opacity(0.001)
        )
    }
    
    // MARK: - Apps Card
    
    private var placeholderAppsCard: some View {
        Button { showAppPickerSheet = true } label: {
            HStack(spacing: 16) {
                Image(systemName: "apps.iphone")
                    .font(.system(size: 24))
                    .foregroundStyle(.white)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Block Apps")
                        .font(.system(.title3, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(appSelectionSubtitle)
                        .font(.footnote)
                        .foregroundStyle(hasSelectedApps ? .blue : .gray)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        }
        .buttonStyle(.plain)
    }
    
    private var hasSelectedApps: Bool {
        !appSelection.applicationTokens.isEmpty || !appSelection.categoryTokens.isEmpty
    }
    
    private var appSelectionSubtitle: String {
        let appCount = appSelection.applicationTokens.count
        let catCount = appSelection.categoryTokens.count
        if appCount == 0 && catCount == 0 {
            return "Select apps to block during focus"
        }
        var parts: [String] = []
        if appCount > 0 { parts.append("\(appCount) app\(appCount == 1 ? "" : "s")") }
        if catCount > 0 { parts.append("\(catCount) categor\(catCount == 1 ? "y" : "ies")") }
        return parts.joined(separator: ", ") + " selected"
    }

    private var informationText: some View {
        Text("Apps you select will be blocked when you start timer or schedule habits linked to this vision.")
            .font(.footnote)
            .foregroundStyle(.gray)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - Actions
    
    private var actionButtons: some View {
        Group {
            if #available(iOS 26.0, *) {
                Button { Task { await handleSaveTap() } } label: {
                    Text(viewModel.isSaving ? "Saving…" : "Save")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.glassProminent)
                .tint(.white)
                .disabled(viewModel.isSaving)
            } else {
                Button { Task { await handleSaveTap() } } label: {
                    Text(viewModel.isSaving ? "Saving…" : "Save")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .clipShape(Capsule())
                }
                .disabled(viewModel.isSaving)
            }
        }
    }
    
    @ViewBuilder
    private var deleteButton: some View {
        if case .edit = viewModel.mode {
            Button(role: .destructive) { viewModel.confirmDelete() } label: {
                Text("Delete \(viewModel.name.isEmpty ? "Vision" : viewModel.name)")
                    .font(.system(.body, weight: .semibold))
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }
    
    // MARK: - Sheets & Bindings
    
    private var errorBinding: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }
    
    private func handleSaveTap() async {
        await viewModel.saveVision()
        guard let id = viewModel.currentVisionId else {
            viewModel.errorMessage = "Unable to load vision identifier."
            return
        }
        
        // Save app blocks if any selected
        if hasSelectedApps {
            let payloads = FamilyActivityEncoder.encode(selection: appSelection, visionGroupId: id)
            do {
                try await VisionService.shared.replaceBlocks(for: id, payloads: payloads)
            } catch {
                #if DEBUG
                print("⚠️ [VisionPickerSheet] Failed to save app blocks: \(error)")
                #endif
                // Show user-friendly error
                viewModel.errorMessage = "Failed to save app blocking settings. Please try again or contact support if the issue persists."
                return // Don't dismiss - let user retry
            }
        }
        
        onSave(id, viewModel.name, viewModel.emoji)
        dismiss()
    }
    
    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
    
    private func loadExistingBlocks(visionId: UUID) async {
        do {
            let payloads = try await VisionService.shared.fetchBlocks(for: visionId)
            // Decode payloads back into FamilyActivitySelection
            // Note: This is a best-effort reconstruction since tokens are opaque
            let appTokens = FamilyActivityEncoder.decodeAppTokens(from: payloads)
            let categoryTokens = FamilyActivityEncoder.decodeCategoryTokens(from: payloads)
            
            // Reconstruct tokens (note: this won't work perfectly since ApplicationToken
            // is opaque, but we store the encoded data so we can try to decode it back)
            var selection = FamilyActivitySelection()
            for data in appTokens {
                if let token = try? JSONDecoder().decode(ApplicationToken.self, from: data) {
                    selection.applicationTokens.insert(token)
                }
            }
            for data in categoryTokens {
                if let token = try? JSONDecoder().decode(ActivityCategoryToken.self, from: data) {
                    selection.categoryTokens.insert(token)
                }
            }
            
            await MainActor.run {
                self.appSelection = selection
            }
        } catch {
            #if DEBUG
            print("⚠️ [VisionPickerSheet] Failed to load existing blocks: \(error)")
            #endif
        }
    }
}

// MARK: - Preview

#Preview {
    VisionPickerSheet(
        mode: .create,
        initialName: "",
        initialEmoji: "⛰️",
        userId: UUID(),
        service: NoopVisionService(),
        onSave: { _, _, _ in }
    )
}

/// Noop service for previews
struct NoopVisionService: VisionManaging {
    func deleteVision(id: UUID) async throws {}
    func upsertVision(userId: UUID, visionId: UUID?, name: String, emoji: String) async throws -> UUID {
        visionId ?? UUID()
    }
    func replaceBlocks(for visionId: UUID, payloads: [VisionBlockPayload]) async throws {}
    func fetchBlocks(for visionId: UUID) async throws -> [VisionBlockPayload] { [] }
}
