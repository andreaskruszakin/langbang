import SwiftUI

/// Question step: priority area to improve.
struct FocusAreaQuestionView: View {
    @Binding var selectedOptions: Set<FocusArea>
    var onContinue: () -> Void

    var body: some View {
        MultiSelectionStepView<FocusArea>(
            title: "What areas do you want to make progress in?",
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
