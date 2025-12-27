import SwiftUI
import FamilyControls
import ManagedSettings

/// Fallback vision info passed when a vision is deleted
struct VisionFallback {
    let id: UUID
    let name: String
    let emoji: String
}

/// Sheet for creating or editing a Vision with name suggestions and emoji picker.
struct VisionPickerSheet: View {
    @StateObject private var viewModel: VisionPickerViewModel
    private let onSave: (UUID, String, String) -> Void
    private let onDelete: ((VisionFallback?) -> Void)?
    private let currentHabitName: String?
    
    @Environment(\.dismiss) private var dismiss
    @State private var isEmojiFirstResponder = false
    @State private var isNameFieldFocused = false
    @State private var showAppPickerSheet = false
    @State private var appSelection = FamilyActivitySelection()
    @State private var initialAppSelection = FamilyActivitySelection()
    @State private var showDiscardDialog = false
    @State private var showDeleteAlert = false
    @State private var fallbackVision: (id: UUID, name: String, emoji: String)? = nil
    @State private var otherHabitsInVisionCount: Int = 0
    @State private var isLoadingApps = false
    @FocusState private var nameFieldFocus: Bool
    
    private var fallbackVisionStruct: VisionFallback? {
        guard let fallback = fallbackVision else { return nil }
        return VisionFallback(id: fallback.id, name: fallback.name, emoji: fallback.emoji)
    }
    
    /// True when any changes have been made that haven't been saved
    private var hasUnsavedChanges: Bool {
        viewModel.hasUnsavedChanges || appSelectionChanged
    }
    
    private var appSelectionChanged: Bool {
        appSelection.applicationTokens != initialAppSelection.applicationTokens ||
        appSelection.categoryTokens != initialAppSelection.categoryTokens
    }

    init(
        mode: VisionPickerViewModel.Mode,
        initialName: String,
        initialEmoji: String,
        userId: UUID?,
        service: VisionManaging,
        currentHabitName: String? = nil,
        onSave: @escaping (UUID, String, String) -> Void,
        onDelete: ((VisionFallback?) -> Void)? = nil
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
        .onChange(of: viewModel.mode) { _, newMode in
            // CRITICAL: Clear apps IMMEDIATELY (synchronously) to prevent view recycling issues
            // This forces SwiftUI to destroy the old Label views before new ones are created
            appSelection = FamilyActivitySelection()
            initialAppSelection = FamilyActivitySelection()
            
            Task {
                switch newMode {
                case .edit(let visionId):
                    #if DEBUG
                    print("🔄 [VisionPickerSheet] Vision switched to \(visionId), reloading apps...")
                    #endif
                    isLoadingApps = true
                    await loadExistingBlocks(visionId: visionId)
                    isLoadingApps = false
                case .create:
                    #if DEBUG
                    print("🔄 [VisionPickerSheet] Creating new vision, apps already cleared")
                    #endif
                    // Already cleared above
                }
            }
        }
        .alert(
            "Are you sure you want to delete this vision?",
            isPresented: $showDeleteAlert
        ) {
            Button("Yes, Delete", role: .destructive) {
                Task {
                    await viewModel.deleteVision()
                    // Pass fallback vision to parent so habit can switch
                    onDelete?(fallbackVisionStruct)
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let fallback = fallbackVision {
                if otherHabitsInVisionCount > 0 {
                    // Warn about other habits being affected
                    Text("This will affect \(otherHabitsInVisionCount + 1) habit\(otherHabitsInVisionCount > 0 ? "s" : "") linked to this vision. All habits will switch to \"\(fallback.emoji) \(fallback.name)\".")
                } else {
                    Text("Your habit will switch to use \"\(fallback.emoji) \(fallback.name)\"")
                }
            } else {
                Text("This vision and its app blocks will be removed.")
            }
        }
        // Legacy confirmation binding (redirects to new alert)
        .onChange(of: viewModel.showDeleteConfirmation) { _, isShowing in
            if isShowing {
                viewModel.showDeleteConfirmation = false
                Task {
                    await loadFallbackVision()
                    showDeleteAlert = true
                }
            }
        }
        // Block system swipe when dirty
        .interactiveDismissDisabled(hasUnsavedChanges)
        // Drag-to-dismiss interceptor (grabber area)
        .overlay(alignment: .top) {
            Color.clear
                .frame(height: 36)
                .contentShape(Rectangle())
                .highPriorityGesture(
                    DragGesture(minimumDistance: 8)
                        .onEnded { value in
                            guard value.translation.height > 12 else { return }
                            if hasUnsavedChanges {
                                showDiscardDialog = true
                            } else {
                                dismiss()
                            }
                        }
                )
        }
    }
    
    // MARK: - Toolbar
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            if hasUnsavedChanges {
                Button {
                    showDiscardDialog = true
                } label: {
                    Image(systemName: "chevron.down").fontWeight(.semibold)
                }
                .confirmationDialog("", isPresented: $showDiscardDialog, titleVisibility: .visible) {
                    Button("Discard Changes", role: .destructive) { dismiss() }
                } message: {
                    Text("Are you sure you want to discard your changes?")
                }
            } else {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.down").fontWeight(.semibold)
                }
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
    
    @ViewBuilder
    private var placeholderAppsCard: some View {
        if isLoadingApps {
            // Show loading state while fetching apps for new vision
            loadingAppsCard
        } else if hasSelectedApps {
            // Show expanded view with selected apps
            // Use vision ID to force complete re-render when switching visions
            selectedAppsSection
                .id("apps-\(viewModel.currentVisionId?.uuidString ?? "new")")
        } else {
            // Show placeholder to add apps
            emptyAppsCard
        }
    }
    
    private var loadingAppsCard: some View {
        HStack(spacing: 16) {
            Image(systemName: "apps.iphone")
                .font(.system(size: 24))
                .foregroundStyle(.white.opacity(0.5))
            VStack(alignment: .leading, spacing: 4) {
                Text("Loading Apps...")
                    .font(.system(.title3, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.5))
            }
            Spacer()
            ProgressView()
                .progressViewStyle(.circular)
                .tint(.white.opacity(0.5))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
    }
    
    private var emptyAppsCard: some View {
        Button { showAppPickerSheet = true } label: {
            HStack(spacing: 16) {
                Image(systemName: "apps.iphone")
                    .font(.system(size: 24))
                    .foregroundStyle(.white)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Block Apps")
                        .font(.system(.title3, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("Select apps to block during focus")
                        .font(.footnote)
                        .foregroundStyle(.gray)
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
    
    private var selectedAppsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header row
            HStack(alignment: .top) {
                HStack(spacing: 10) {
                    Image(systemName: "apps.iphone")
                        .font(.system(size: 22))
                        .foregroundStyle(.white)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Apps")
                            .font(.system(.title3, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(appCountText)
                            .font(.footnote)
                            .foregroundStyle(.gray)
                    }
                }
                Spacer()
                Button { showAppPickerSheet = true } label: {
                    Text("Add / Remove")
                        .font(.system(.subheadline, weight: .medium))
                        .foregroundStyle(.blue)
                }
            }
            
            // Apps list card
            // Use vision ID in the key to force complete re-render when switching visions
            let visionKey = viewModel.currentVisionId?.uuidString ?? "new"
            VStack(spacing: 0) {
                let appTokensArray = Array(appSelection.applicationTokens)
                let categoryTokensArray = Array(appSelection.categoryTokens)
                
                ForEach(Array(appTokensArray.enumerated()), id: \.offset) { index, token in
                    HStack(spacing: 14) {
                        Label(token)
                            .labelStyle(.iconOnly)
                            .font(.system(size: 36))
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        Label(token)
                            .labelStyle(.titleOnly)
                            .font(.system(.title3, weight: .medium))
                            .foregroundStyle(.white)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    // Use vision key + index for unique identity
                    .id("\(visionKey)-app-\(index)")
                    
                    if index < appTokensArray.count - 1 || !categoryTokensArray.isEmpty {
                        Divider()
                            .background(Color.gray.opacity(0.3))
                            .padding(.horizontal, 16)
                    }
                }
                
                ForEach(Array(categoryTokensArray.enumerated()), id: \.offset) { index, token in
                    HStack(spacing: 14) {
                        Label(token)
                            .labelStyle(.iconOnly)
                            .font(.system(size: 36))
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        Label(token)
                            .labelStyle(.titleOnly)
                            .font(.system(.title3, weight: .medium))
                            .foregroundStyle(.white)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    // Use vision key + index for unique identity
                    .id("\(visionKey)-cat-\(index)")
                    
                    if index < categoryTokensArray.count - 1 {
                        Divider()
                            .background(Color.gray.opacity(0.3))
                            .padding(.horizontal, 16)
                    }
                }
            }
            .background(Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }
    
    private var hasSelectedApps: Bool {
        !appSelection.applicationTokens.isEmpty || !appSelection.categoryTokens.isEmpty
    }
    
    private var appCountText: String {
        let appCount = appSelection.applicationTokens.count
        let catCount = appSelection.categoryTokens.count
        let total = appCount + catCount
        return "\(total) app\(total == 1 ? "" : "s")"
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
        #if DEBUG
        print("📱 [VisionPickerSheet] Loading blocks for vision \(visionId)...")
        #endif
        
        do {
            let payloads = try await VisionService.shared.fetchBlocks(for: visionId)
            #if DEBUG
            print("📱 [VisionPickerSheet] Fetched \(payloads.count) payloads for vision \(visionId)")
            #endif
            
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
            
            #if DEBUG
            print("📱 [VisionPickerSheet] Decoded \(selection.applicationTokens.count) apps, \(selection.categoryTokens.count) categories for vision \(visionId)")
            #endif

            await MainActor.run {
                self.appSelection = selection
                self.initialAppSelection = selection // Track original state for change detection
                #if DEBUG
                print("📱 [VisionPickerSheet] App selection updated for vision \(visionId): \(self.appSelection.applicationTokens.count) apps")
                #endif
            }
        } catch {
            #if DEBUG
            print("⚠️ [VisionPickerSheet] Failed to load existing blocks: \(error)")
            #endif
        }
    }
    
    private func loadFallbackVision() async {
        do {
            // Get the most recent vision (excluding the one being deleted) as fallback
            // Only creates "Better Me" if no other visions exist
            guard let currentVisionId = viewModel.currentVisionId else { return }
            
            let fallbackVisionGroup = try await SupabaseManager.shared.visionGroupsService
                .fetchMostRecentVision(excluding: currentVisionId)

            // Count how many OTHER habits are in this vision (excluding current one)
            let totalInVision = try await SupabaseManager.shared.habitsCrudService.countHabitsInVision(currentVisionId)
            // Subtract 1 for the current habit being edited
            let otherCount = max(0, totalInVision - 1)

            await MainActor.run {
                self.fallbackVision = (
                    id: fallbackVisionGroup.id,
                    name: fallbackVisionGroup.name,
                    emoji: fallbackVisionGroup.emoji ?? VisionGroupsService.defaultVisionEmoji
                )
                self.otherHabitsInVisionCount = otherCount
            }
        } catch {
            #if DEBUG
            print("⚠️ [VisionPickerSheet] Failed to load fallback vision: \(error)")
            #endif
            // Can't provide fallback without valid ID - will be nil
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
