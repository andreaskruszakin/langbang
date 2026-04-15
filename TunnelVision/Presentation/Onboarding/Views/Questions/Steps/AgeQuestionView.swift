import SwiftUI

struct AgeQuestionView: View {
    @Binding var selectedOption: AgeRange?
    var onContinue: () -> Void

    var body: some View {
        SelectionStepView<AgeRange>(
            title: "How old are you?",
            options: AgeRange.allCases,
            optionTitle: { $0.title },
            optionIcon: { $0.iconName },
            selectedOption: $selectedOption,
            onContinue: onContinue
        )
    }
}
