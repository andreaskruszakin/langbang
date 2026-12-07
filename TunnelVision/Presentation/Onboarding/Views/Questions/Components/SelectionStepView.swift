import SwiftUI

/// Generic single-choice selection screen for onboarding questions.
struct SelectionStepView<T: Identifiable & Equatable>: View {
    let title: String
    var helperText: String? = nil
    let options: [T]
    let optionTitle: (T) -> String
    let optionIcon: (T) -> String?
    @Binding var selectedOption: T?
    var onContinue: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text(title)
                .font(.title.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let helperText {
                Text(helperText)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.72))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            VStack(spacing: 12) {
                ForEach(options) { option in
                    optionRow(option)
                }
            }
            Spacer()
            
            primaryCTA
        }
    }
    
    private func optionRow(_ option: T) -> some View {
        let isSelected = selectedOption?.id == option.id
        return OnboardingQuestionOptionButton(
            iconName: optionIcon(option),
            title: optionTitle(option),
            isSelected: isSelected
        ) {
            selectedOption = option
        }
    }
    
    private var primaryCTA: some View {
        let isEnabled = selectedOption != nil
        
        return Group {
            if #available(iOS 26.0, *) {
                Button(action: onContinue) {
                    Text("Next")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .foregroundStyle(isEnabled ? .black : .gray)
                }
                .tint(isEnabled ? .white : .white.opacity(0.45))
                .buttonStyle(.glassProminent)
                .disabled(!isEnabled)
            } else {
                Button(action: onContinue) {
                    Text("Next")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .foregroundStyle(isEnabled ? .black : .gray)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.white.opacity(isEnabled ? 1 : 0.2))
                        )
                }
                .buttonStyle(.plain)
                .disabled(!isEnabled)
            }
        }
        .padding(.bottom, 24)
    }
}

// MARK: - Convenience Initializers

extension SelectionStepView where T == RoutineSatisfaction {
    init(
        title: String,
        selectedOption: Binding<T?>,
        onContinue: @escaping () -> Void
    ) {
        self.title = title
        self.options = RoutineSatisfaction.allCases
        self.optionTitle = { $0.title }
        self.optionIcon = { $0.iconName }
        self._selectedOption = selectedOption
        self.onContinue = onContinue
    }
}

extension SelectionStepView where T == BlockerType {
    init(
        title: String,
        selectedOption: Binding<T?>,
        onContinue: @escaping () -> Void
    ) {
        self.title = title
        self.options = BlockerType.allCases
        self.optionTitle = { $0.title }
        self.optionIcon = { $0.iconName }
        self._selectedOption = selectedOption
        self.onContinue = onContinue
    }
}

extension SelectionStepView where T == ScreenTimeRange {
    init(
        title: String,
        helperText: String? = nil,
        selectedOption: Binding<T?>,
        onContinue: @escaping () -> Void
    ) {
        self.title = title
        self.helperText = helperText
        self.options = ScreenTimeRange.allCases
        self.optionTitle = { $0.title }
        self.optionIcon = { $0.iconName }
        self._selectedOption = selectedOption
        self.onContinue = onContinue
    }
}

// MARK: - Previews

#Preview("Routine Satisfaction") {
    ZStack {
        AppBackground()
        SelectionStepView<RoutineSatisfaction>(
            title: "How satisfied are you with\nyour daily routines?",
            selectedOption: .constant(.inconsistent),
            onContinue: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}

#Preview("Blocker Type") {
    ZStack {
        AppBackground()
        SelectionStepView<BlockerType>(
            title: "What usually\ngets in the way?",
            selectedOption: .constant(.lowEnergy),
            onContinue: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}
