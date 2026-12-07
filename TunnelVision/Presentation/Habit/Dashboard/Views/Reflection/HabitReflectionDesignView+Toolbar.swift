import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

extension HabitReflectionDesignView {
    // MARK: - Navigation

    var navigationTitle: String {
        "Reflection"
    }

    @ToolbarContentBuilder
    var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(action: dismissAction) {
                Image(systemName: "chevron.left")
                    .font(.headline.weight(.semibold))
            }
            .accessibilityLabel("Back")
            .tint(DSColors.textPrimary)
        }

        ToolbarItem(placement: .confirmationAction) {
            Button("Done", systemImage: "checkmark", action: saveAndDismissAction)
            .disabled(!vm.canSave)
            .accessibilityLabel("Save reflection")
        }

        if vm.layout != .edit {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    ForEach(HabitReflectionDeepeningMode.allCases) { mode in
                        Button(mode.title) {
                            vm.goDeeper(using: mode)
                        }
                    }
                } label: {
                    Image(systemName: "apple.intelligence")
                        .font(.headline.weight(.semibold))
                }
                .tint(DSColors.textPrimary)
                .disabled(!vm.canGoDeeper)
                .accessibilityLabel("Go deeper mode")
            }
        }

        if vm.layout != .edit {
            keyboardToolbar
        }
    }

    // MARK: - Keyboard Toolbar

    @ToolbarContentBuilder
    private var keyboardToolbar: some ToolbarContent {
        if #available(iOS 26.0, *) {
            ToolbarItemGroup(placement: .keyboard) {
                keyboardToolbarButtons
            }
            .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItemGroup(placement: .keyboard) {
                keyboardToolbarButtons
            }
        }
    }

    private var keyboardToolbarButtons: some View {
        HStack(spacing: 12) {
            undoRedoControlGroup
            Spacer(minLength: 0)

            Button(vm.isThinking ? "Thinking..." : "Go deeper", action: vm.goDeeper)
                .font(.callout.weight(.semibold))
                .foregroundStyle(goDeeperForeground)
                .lineLimit(1)
                .padding(.horizontal, 22)
                .frame(minWidth: 148)
                .frame(height: accessoryControlSize)
                .modifier(PillGlassModifier())
            .buttonStyle(.plain)
            .disabled(!vm.canGoDeeper)
            .accessibilityLabel("Go deeper")

            Button(action: dismissKeyboardAction) {
                Image(systemName: "keyboard.chevron.compact.down.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(saveButtonForeground)
                    .frame(width: accessoryControlSize, height: accessoryControlSize)
            }
            .modifier(CircleGlassModifier())
            .buttonStyle(.plain)
            .accessibilityLabel("Close keyboard")
        }
        .padding(.horizontal, 4)
        .padding(.top, 6)
        .padding(.bottom, 32)
    }

    // MARK: - Keyboard Controls

    private var undoRedoControlGroup: some View {
        HStack(spacing: 6) {
            Button(action: undoAIDeepeningAction) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(vm.canUndoAIDeepening ? DSColors.textPrimary : DSColors.textTertiary)
                    .frame(width: 44, height: accessoryControlSize)
            }
            .buttonStyle(.plain)
            .disabled(!vm.canUndoAIDeepening)
            .accessibilityLabel("Undo AI response")

            Button(action: redoAIDeepeningAction) {
                Image(systemName: "arrow.uturn.forward")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(vm.canRedoAIDeepening ? DSColors.textPrimary : DSColors.textTertiary)
                    .frame(width: 44, height: accessoryControlSize)
            }
            .buttonStyle(.plain)
            .disabled(!vm.canRedoAIDeepening)
            .accessibilityLabel("Redo AI response")
        }
        .frame(height: accessoryControlSize)
        .padding(.horizontal, 6)
        .modifier(PillGlassModifier())
    }

    // MARK: - Actions

    private func dismissAction() {
        if hasUnsavedChanges {
            showDiscardChangesAlert = true
        } else {
            dismiss()
        }
    }

    private func saveAndDismissAction() {
        Task { @MainActor in
            let didSave = await vm.saveReflection()
            if didSave {
                dismiss()
            }
        }
    }

    private func dismissKeyboardAction() {
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }

    private func undoAIDeepeningAction() {
        let wasDraftFocused = isDraftEditorFocused()
        vm.undoAIDeepening()
        guard wasDraftFocused else { return }
        setDraftEditorFocusWithoutAnimation()
    }

    private func redoAIDeepeningAction() {
        let wasDraftFocused = isDraftEditorFocused()
        vm.redoAIDeepening()
        guard wasDraftFocused else { return }
        setDraftEditorFocusWithoutAnimation()
    }

    // MARK: - Styling

    private var goDeeperForeground: Color {
        vm.canGoDeeper ? DSColors.textPrimary : DSColors.textTertiary
    }

    private var saveButtonForeground: Color {
        Color.black.opacity(0.82)
    }

    private var accessoryControlSize: CGFloat { 52 }
}

// MARK: - Glass Modifiers

private struct PillGlassModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.interactive())
        } else {
            content
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.16), lineWidth: 1)
                )
        }
    }
}

private struct CircleGlassModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.tint(.white).interactive())
        } else {
            content
                .background(.ultraThinMaterial, in: Circle())
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.16), lineWidth: 1)
                )
        }
    }
}
