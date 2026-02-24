import SwiftUI

/// Question step: priority area to improve.
struct FocusAreaQuestionView: View {
    @Binding var selectedOptions: Set<FocusArea>
    var onContinue: () -> Void

    var body: some View {
        MultiSelectionStepView<FocusArea>(
            title: "Which areas matter most\nto improve right now?",
            helperText: "Choose up to 3",
            options: FocusArea.allCases,
            optionTitle: { $0.title },
            optionIcon: { $0.iconName },
            selectedOptions: $selectedOptions,
            maxSelections: 3,
            onContinue: onContinue
        )
    }
}
