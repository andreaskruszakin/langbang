import SwiftUI

/// Question step: typical nightly sleep amount.
struct SleepDurationQuestionView: View {
    @Binding var selectedOption: SleepDuration?
    var onContinue: () -> Void

    var body: some View {
        SelectionStepView<SleepDuration>(
            title: "How much sleep do you get\non most nights?",
            options: SleepDuration.allCases,
            optionTitle: { $0.title },
            optionIcon: { $0.iconName },
            selectedOption: $selectedOption,
            onContinue: onContinue
        )
    }
}
