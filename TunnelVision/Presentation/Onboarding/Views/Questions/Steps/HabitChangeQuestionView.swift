import SwiftUI

/// Question step: habits the user wants to change.
struct HabitChangeQuestionView: View {
    @Binding var selectedOptions: Set<HabitChangeOption>
    var onContinue: () -> Void

    var body: some View {
        MultiSelectionStepView<HabitChangeOption>(
            title: "What habit would you like to change?",
            helperText: "Select one or multiple",
            options: HabitChangeOption.allCases,
            optionTitle: { $0.title },
            optionIcon: { $0.iconName },
            selectedOptions: $selectedOptions,
            scrollableOptions: true,
            onContinue: onContinue
        )
    }
}

