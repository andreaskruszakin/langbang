import SwiftUI
import FamilyControls

struct VisionPickerSheet: View {
    @StateObject private var viewModel: VisionPickerViewModel
    private let onSave: (UUID, String, String, FamilyActivitySelection) -> Void
    private let onDelete: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var isEmojiFirstResponder = false

    init(
        mode: VisionPickerViewModel.Mode,
        initialName: String,
        initialEmoji: String,
        initialSelection: FamilyActivitySelection,
        userId: UUID?,
        service: VisionManaging,
        screenTimeManager: VisionScreenTimeManaging,
        onSave: @escaping (UUID, String, String, FamilyActivitySelection) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        _viewModel = StateObject(
            wrappedValue: VisionPickerViewModel(
                mode: mode,
                initialName: initialName,
                initialEmoji: initialEmoji,
                initialSelection: initialSelection,
                userId: userId,
                service: service,
                screenTimeManager: screenTimeManager
            )
        )
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 48) {
                header

                // Only the gap between these two is 12pt now
                VStack(alignment: .leading, spacing: 12) {
                    VisionAppsCard(selection: $viewModel.selection) {
                        viewModel.beginSelectingApps()
                    }

                    informationText
                }

                // Save + Delete grouped to enforce an 8pt gap
                VStack(spacing: 32) {
                    actionButtons

                    if case .edit = viewModel.mode {
                        Button(role: .destructive) {
                            viewModel.confirmDelete()
                        } label: {
                            Text("Delete \(viewModel.name.isEmpty ? "Vision" : viewModel.name)")
                                .font(.system(.body, weight: .semibold))
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 32)
            .padding(.bottom, 40)
        }
        .background(Color(.systemGray6).ignoresSafeArea())
        .familyActivityPicker(isPresented: $viewModel.isFamilyPickerPresented, selection: $viewModel.selection)
        .alert("Unable to Save", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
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

    private var header: some View {
        HStack(spacing: 0) {
            Button {
                isEmojiFirstResponder = true
            } label: {
                Text(viewModel.emoji)
                    .font(.system(.title))
                    .foregroundStyle(.primary)
                    .accessibilityLabel("Vision emoji")
            }
            .buttonStyle(.plain)
            .background(
                EmojiKeyboardTextField(
                    capturedEmoji: Binding<String?>(
                        get: { viewModel.emoji }, // promote String to String?
                        set: { newValue in
                            if let e = newValue, !e.isEmpty {
                                viewModel.emoji = e
                            }
                        }
                    ),
                    isFirstResponder: $isEmojiFirstResponder
                )
                .frame(width: 0, height: 0)
                .opacity(0.001)
            )

            TextField("Vision name", text: $viewModel.name)
                .font(.system(.title, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .frame(height: 44)
                .frame(maxWidth: .infinity, alignment: .leading)
                .clipShape(RoundedRectangle(cornerRadius: 16))

            Spacer(minLength: 12)

            VisionPickerMenu(
                selectedVision: $viewModel.selectedVision,
                onSelectVision: { _ in },
                onCreateNewVision: {
                    viewModel.beginCreateNewVision()
                }
            )
        }
    }

    private var informationText: some View {
        Text("Selected apps will be blocked during your habit")
            .font(.footnote)
            .foregroundStyle(.gray)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actionButtons: some View {
        if #available(iOS 26.0, *) {
            return AnyView(
                Button {
                    Task { await handleSaveTap() }
                } label: {
                    Text(viewModel.isSaving ? "Saving…" : "Save")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.glassProminent)
                .tint(.white)
                .disabled(viewModel.isSaving)
            )
        } else {
            return AnyView(
                Button {
                    Task { await handleSaveTap() }
                } label: {
                    Text(viewModel.isSaving ? "Saving…" : "Save")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .clipShape(Capsule())
                }
                .disabled(viewModel.isSaving)
            )
        }
    }
}

#Preview {
    VisionPickerSheet(
        mode: .create,
        initialName: "",
        initialEmoji: "⛰️",
        initialSelection: FamilyActivitySelection(),
        userId: UUID(),
        service: NoopVisionService(),
        screenTimeManager: NoopVisionScreenTimeManager(),
        onSave: { _, _, _, _ in }
    )
    .preferredColorScheme(.dark)
}

struct NoopVisionService: VisionManaging {
    func deleteVision(id: UUID) async throws {}
    func upsertVision(userId: UUID, visionId: UUID?, name: String, emoji: String) async throws -> UUID {
        visionId ?? UUID()
    }
    func replaceBlocks(for visionId: UUID, payloads: [VisionBlockPayload]) async throws {}
    func fetchBlocks(for visionId: UUID) async throws -> [VisionBlockPayload] { [] }
}

struct NoopVisionScreenTimeManager: VisionScreenTimeManaging {
    func refreshShielding(for selection: FamilyActivitySelection) async throws {}
    func blocks(for visionId: UUID, selection: FamilyActivitySelection) -> [VisionBlockPayload] { [] }
    func selection(from blocks: [VisionBlockPayload]) -> FamilyActivitySelection { FamilyActivitySelection() }
}

private extension VisionPickerSheet {
    func handleSaveTap() async {
        await viewModel.saveVision()
        guard let id = viewModel.currentVisionId else {
            viewModel.errorMessage = "Unable to load vision identifier."
            #if DEBUG
            print("❌ [VisionPickerSheet] Missing vision id after save")
            #endif
            return
        }
        onSave(id, viewModel.name, viewModel.emoji, viewModel.selection)
        dismiss()
    }
}
