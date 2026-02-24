import SwiftUI

/// Question step 1: routine satisfaction.
struct RoutineSatisfactionQuestionView: View {
    @Binding var selectedOption: RoutineSatisfaction?
    var onContinue: () -> Void

    var body: some View {
        SelectionStepView<RoutineSatisfaction>(
            title: "How consistent do your\nroutines feel right now?",
            selectedOption: $selectedOption,
            onContinue: onContinue
        )
    }
}
