import SwiftUI

/// Question step: primary habit blockers.
struct BlockerTypeQuestionView: View {
    @Binding var selectedOptions: Set<BlockerType>
    var onContinue: () -> Void

    var body: some View {
        MultiSelectionStepView<BlockerType>(
            title: "What makes sticking to habits\nhard for you?",
            options: BlockerType.allCases,
            optionTitle: { $0.title },
            optionIcon: { $0.iconName },
            selectedOptions: $selectedOptions,
            maxSelections: 3,
            onContinue: onContinue
        )
    }
}
