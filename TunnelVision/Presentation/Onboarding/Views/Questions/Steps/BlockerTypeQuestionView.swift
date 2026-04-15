import SwiftUI

/// Question step: daily screen time.
struct BlockerTypeQuestionView: View {
    @Binding var selectedOption: ScreenTimeRange?
    var onContinue: () -> Void

    var body: some View {
        SelectionStepView<ScreenTimeRange>(
            title: "What’s your daily\nscreen time?",
            helperText: "On your phone only. Your best guess is ok.",
            selectedOption: $selectedOption,
            onContinue: onContinue
        )
    }
}
