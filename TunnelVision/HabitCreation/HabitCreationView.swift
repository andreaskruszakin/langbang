import SwiftUI
import FamilyControls

/// Container for creating a habit with segmented editors (Schedule/Track/Timer).
struct HabitCreationView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: HabitCreationViewModel
    @State private var showVisionPicker: Bool = false
    @State private var previousSelectedSegmentAttributes: [NSAttributedString.Key: Any]?
    @State private var previousNormalSegmentAttributes: [NSAttributedString.Key: Any]?
    @State private var isEmojiFirstResponder = false
    private let visionScreenTimeManager = VisionScreenTimeManager()

    init(viewModel: HabitCreationViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        ScrollView {
            bodyContent
        }
        .scrollDisabled(true)
        .scrollDismissesKeyboard(.interactively)
        .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192))
        .preferredColorScheme(.dark)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
            Button("OK") { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .sheet(isPresented: $showVisionPicker) {
            VisionPickerSheet(
                mode: viewModel.visionId.map { .edit(id: $0) } ?? .create,
                initialName: viewModel.draft.visionTag ?? "",
                initialEmoji: viewModel.visionEmoji ?? "⛰️",
                initialSelection: viewModel.visionSelection,
                userId: SupabaseManager.shared.currentUser?.id,
                service: VisionService.shared,
                screenTimeManager: visionScreenTimeManager,
                onSave: { visionId, name, emoji, selection in
                    viewModel.draft.visionTag = name.isEmpty ? nil : name
                    viewModel.visionEmoji = emoji.isEmpty ? nil : emoji
                    viewModel.visionId = visionId
                    viewModel.visionSelection = selection
                    viewModel.draft.blockedApps = []
                    showVisionPicker = false
                },
                onDelete: {
                    viewModel.draft.visionTag = nil
                    viewModel.visionEmoji = nil
                    viewModel.visionId = nil
                    viewModel.visionSelection = FamilyActivitySelection()
                    viewModel.draft.blockedApps = []
                    showVisionPicker = false
                }
            )
        }
        .onAppear(perform: configureSegmentedControlAppearance)
        .onDisappear(perform: restoreSegmentedControlAppearance)
    }

    @ViewBuilder
    private var bodyContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            typePicker
            nameRow
            editorSection
            DayPickerView(selectedDays: $viewModel.draft.selectedDays)
            VisionPickerRow(onTap: { showVisionPicker = true }, value: viewModel.draft.visionTag)
            // HealthSyncRow() // Temporarily hidden
            Spacer()
            saveButtonBar
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .padding(.horizontal, 16)
        .padding(.top, 40)
        .padding(.bottom, 24)
    }

    @ViewBuilder
    private var typePicker: some View {
        Picker("Type", selection: $viewModel.draft.type) {
            Text("Schedule").tag(HabitType.schedule)
            Text("Track").tag(HabitType.track)
            Text("Timer").tag(HabitType.timer)
        }
        .pickerStyle(.segmented)
        .tint(.white)
        .colorMultiply(.white)
        .padding(.bottom, 1)
        .background(
            RoundedRectangle(cornerRadius: 64)
                .fill(Color.white.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 64)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 64))
    }

    @ViewBuilder
    private var editorSection: some View {
        switch viewModel.draft.type {
        case .schedule:
            ScheduleEditorView(draft: $viewModel.draft)
        case .track:
            TrackEditorView(draft: $viewModel.draft)
        case .timer:
            TimerEditorView(draft: $viewModel.draft)
        }
    }

    private var nameRow: some View {
        HStack(spacing: 0) {
            Button {
                isEmojiFirstResponder = true
            } label: {
                Text(viewModel.draft.emoji ?? "🔥")
                    .font(.system(.title))
                    .foregroundStyle(.primary)
            }
            .buttonStyle(.plain)
            .background(
                EmojiKeyboardTextField(
                    capturedEmoji: Binding(
                        get: { viewModel.draft.emoji },
                        set: { viewModel.draft.emoji = $0 }
                    ),
                    isFirstResponder: $isEmojiFirstResponder
                )
                .frame(width: 0, height: 0)
                .opacity(0.001)
            )
            TextField("Habit name", text: Binding(
                get: { viewModel.draft.name },
                set: { viewModel.draft.name = $0 }
            ))
            .font(.system(size: 22, weight: .medium))
            .textInputAutocapitalization(.sentences)
            .foregroundStyle(.white)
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

    private var saveButtonBar: some View {
        VStack(spacing: 0) {
            Group {
                if #available(iOS 26.0, *) {
                    Button(action: { Task { if await viewModel.save() { dismiss() } } }) {
                        Text(viewModel.isSaving ? "Saving…" : "Save")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(.black)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.white)
                    .disabled(!viewModel.isValid || viewModel.isSaving)
                } else {
                    Button(action: { Task { if await viewModel.save() { dismiss() } } }) {
                        Text(viewModel.isSaving ? "Saving…" : "Save")
                            .font(.headline)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.white)
                            .clipShape(Capsule())
                    }
                    .disabled(!viewModel.isValid || viewModel.isSaving)
                }
            }
        }
    }

    private func configureSegmentedControlAppearance() {
        let appearance = UISegmentedControl.appearance()
        previousSelectedSegmentAttributes = appearance.titleTextAttributes(for: .selected)
        previousNormalSegmentAttributes = appearance.titleTextAttributes(for: .normal)
        appearance.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
        appearance.setTitleTextAttributes([.foregroundColor: UIColor.lightGray], for: .normal)
    }

    private func restoreSegmentedControlAppearance() {
        let appearance = UISegmentedControl.appearance()
        if let previousSelectedSegmentAttributes {
            appearance.setTitleTextAttributes(previousSelectedSegmentAttributes, for: .selected)
        } else {
            appearance.setTitleTextAttributes(nil, for: .selected)
        }
        if let previousNormalSegmentAttributes {
            appearance.setTitleTextAttributes(previousNormalSegmentAttributes, for: .normal)
        } else {
            appearance.setTitleTextAttributes(nil, for: .normal)
        }
    }
}

#Preview {
    let vm = HabitCreationViewModel(habitService: HabitService(client: SupabaseManager.shared.client, getCurrentUserId: { SupabaseManager.shared.currentUser?.id }), initial: HabitDraft(name: "Drink water", emoji: "💧", type: .track))
    return NavigationStack { HabitCreationView(viewModel: vm) }.preferredColorScheme(.dark)
}
