import SwiftUI

/// Generic single-choice selection screen for onboarding questions.
struct SelectionStepView<T: Identifiable & Equatable>: View {
    let title: String
    let options: [T]
    let optionTitle: (T) -> String
    @Binding var selectedOption: T?
    var onContinue: () -> Void
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            // Title
            Text(title)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
            
            // Options
            VStack(spacing: 12) {
                ForEach(options) { option in
                    optionRow(option)
                }
            }
            
            Spacer()
            
            // Continue button
            primaryCTA
        }
    }
    
    private func optionRow(_ option: T) -> some View {
        let isSelected = selectedOption?.id == option.id
        return Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                selectedOption = option
            }
        } label: {
            Text(optionTitle(option))
                .font(.headline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .foregroundStyle(.white)
                .background {
                    Capsule(style: .continuous)
                        .fill(isSelected ? Color.blue : Color.white.opacity(0.08))
                }
                .foregroundStyle(isSelected ? .black : .white)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(optionTitle(option))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    
    private var primaryCTA: some View {
        let isEnabled = selectedOption != nil
        
        return Group {
            if #available(iOS 26.0, *) {
                Button(action: onContinue) {
                    Text("Continue")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .foregroundStyle(isEnabled ? .black : .gray)
                }
                .tint(isEnabled ? .white : .white.opacity(0.45))
                .buttonStyle(.glassProminent)
                .disabled(!isEnabled)
            } else {
                Button(action: onContinue) {
                    Text("Continue")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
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
        self._selectedOption = selectedOption
        self.onContinue = onContinue
    }
}

// MARK: - Previews

#Preview("Routine Satisfaction") {
    ZStack {
        Color.black.ignoresSafeArea()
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
        Color.black.ignoresSafeArea()
        SelectionStepView<BlockerType>(
            title: "What usually\ngets in the way?",
            selectedOption: .constant(.scrolling),
            onContinue: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}
