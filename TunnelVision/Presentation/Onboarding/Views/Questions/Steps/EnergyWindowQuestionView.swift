import SwiftUI

/// Question step: highest energy window.
struct EnergyWindowQuestionView: View {
    @Binding var selectedOption: EnergyWindow?
    var onContinue: () -> Void

    var body: some View {
        SelectionStepView<EnergyWindow>(
            title: "When do you usually have\nthe most energy?",
            options: EnergyWindow.allCases,
            optionTitle: { $0.title },
            optionIcon: { $0.iconName },
            selectedOption: $selectedOption,
            onContinue: onContinue
        )
    }
}
