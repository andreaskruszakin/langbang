import SwiftUI

struct HabitReflectionDesignView: View {
    // MARK: - Types

    enum InputFocusField: Hashable {
        case draft
    }

    // MARK: - Environment

    @Environment(\.dismiss) var dismiss

    // MARK: - State

    @State var vm: HabitReflectionDesignViewModel
    @State var showDiscardChangesAlert = false
    @SwiftUI.FocusState private var focusedField: InputFocusField?
    @State private var didCaptureInitialState = false
    @State private var initialHeadline = ""
    @State private var initialDraftText = ""
    @State private var initialMessages: [HabitReflectionDesignMessage] = []
    @State private var initialLayout: HabitReflectionDesignLayout = .compose
    @State private var initialTimestampText: String?

    // MARK: - Init

    init(factory: PresentationDependencyFactory) {
        _vm = State(initialValue: factory.habits.makeHabitReflectionDesignViewModel())
    }

    init(viewModel: HabitReflectionDesignViewModel) {
        _vm = State(initialValue: viewModel)
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            backgroundLayer
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    content
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, isDraftEditorFocused() ? typingScrollBottomInset : 28)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        .toolbar { toolbarContent }
        .interactiveDismissDisabled(hasUnsavedChanges)
        .alert("Discard changes?", isPresented: $showDiscardChangesAlert) {
            Button("Keep Editing", role: .cancel) { }
            Button("Discard Changes", role: .destructive) {
                dismiss()
            }
        } message: {
            Text("You have unsaved reflection changes. If you close now, your edits will be lost.")
        }
        .onAppear {
            if !isRunningInPreview {
                vm.refreshAvailability()
                vm.migrateMessagesIntoDraftIfNeeded()
            }
            captureInitialStateIfNeeded()
        }
        .onChange(of: vm.isThinking) { _, isThinking in
            guard !isThinking, vm.layout != .edit else { return }
            focusDraftEditor()
        }
        .onDisappear {
            vm.cancelThinking()
        }
    }

    // MARK: - Computed

    var hasUnsavedChanges: Bool {
        guard didCaptureInitialState else { return false }

        return vm.headline != initialHeadline
            || vm.draftText != initialDraftText
            || vm.messages != initialMessages
            || vm.layout != initialLayout
            || vm.timestampText != initialTimestampText
    }

    // MARK: - Helpers

    func captureInitialStateIfNeeded() {
        guard !didCaptureInitialState else { return }

        initialHeadline = vm.headline
        initialDraftText = vm.draftText
        initialMessages = vm.messages
        initialLayout = vm.layout
        initialTimestampText = vm.timestampText
        didCaptureInitialState = true
    }

    func focusDraftEditor() {
        Task { @MainActor in
            focusedField = .draft
        }
    }

    func isDraftEditorFocused() -> Bool {
        focusedField == .draft
    }

    func setDraftEditorFocusWithoutAnimation() {
        var transaction = Transaction()
        transaction.animation = nil
        withTransaction(transaction) {
            focusedField = .draft
        }
    }

    var draftFocusBinding: SwiftUI.FocusState<InputFocusField?>.Binding {
        $focusedField
    }

    var typingScrollBottomInset: CGFloat {
        220
    }

    private var isRunningInPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }
}
