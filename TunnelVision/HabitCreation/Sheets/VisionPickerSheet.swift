import SwiftUI

struct VisionPickerSheet: View {
    @StateObject private var viewModel: VisionPickerViewModel
    private let onSave: (UUID, String, String) -> Void
    private let onDelete: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var isEmojiFirstResponder = false
    @State private var showPlaceholderSheet = false

    init(
        mode: VisionPickerViewModel.Mode,
        initialName: String,
        initialEmoji: String,
        userId: UUID?,
        service: VisionManaging,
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
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 48) {
                header

                // Only the gap between these two is 12pt now
                VStack(alignment: .leading, spacing: 12) {
                    placeholderAppsCard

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
        .sheet(isPresented: $showPlaceholderSheet) {
            VStack(spacing: 16) {
                Text("This feature is currently in development.")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)
                Button("Close") { showPlaceholderSheet = false }
                    .font(.system(.body, weight: .semibold))
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .background(Color.black.ignoresSafeArea())
        }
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
        Text("In future updates you’ll be able to block distracting apps for this vision.")
            .font(.footnote)
            .foregroundStyle(.gray)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var placeholderAppsCard: some View {
        Button {
            showPlaceholderSheet = true
        } label: {
            HStack(spacing: 16) {
                Image(systemName: "apps.iphone")
                    .font(.system(size: 24))
                    .foregroundStyle(.white)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Select Apps")
                        .font(.system(.title3, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("App blocking is coming soon.")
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
        userId: UUID(),
        service: NoopVisionService(),
        onSave: { _, _, _ in }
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
        onSave(id, viewModel.name, viewModel.emoji)
        dismiss()
    }
}
