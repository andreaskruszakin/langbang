import SwiftUI

/// Generic single-choice selection screen that works with any Identifiable type.
/// Replaces QuestionStepView with type-safe generics for the Momentum Gap flow.
struct SelectionStepView<T: Identifiable & Equatable>: View {
    let title: String
    let detail: String?
    let options: [T]
    let optionTitle: (T) -> String
    @Binding var selectedOption: T?
    let progressLabel: String?
    var onContinue: () -> Void
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            header
            
            VStack(spacing: 12) {
                ForEach(options) { option in
                    optionRow(option)
                }
            }
            
            Spacer()
            
            primaryCTA
        }
        .foregroundStyle(.white)
    }
    
    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let progressLabel {
                Text(progressLabel)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.gray)
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.title2.weight(.semibold))
                    .multilineTextAlignment(.leading)
                if let detail {
                    Text(detail)
                        .font(.callout)
                        .foregroundStyle(.gray)
                }
            }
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
                        .fill(isSelected ? Color.accentColor : Color.white.opacity(0.08))
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(optionTitle(option))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    
    private var primaryCTA: some View {
        let label = Text("Continue")
            .font(.headline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        let isEnabled = selectedOption != nil
        
        return Group {
            if #available(iOS 26.0, *) {
                Button(action: onContinue) {
                    label
                        .foregroundStyle(isEnabled ? Color.black : Color.gray)
                }
                .tint(isEnabled ? .white : .white.opacity(0.45))
                .buttonStyle(.glassProminent)
                .disabled(!isEnabled)
            } else {
                Button(action: onContinue) {
                    label
                        .foregroundStyle(isEnabled ? Color.black : Color.gray)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.white.opacity(isEnabled ? 1 : 0.2))
                        )
                }
                .buttonStyle(.plain)
                .disabled(!isEnabled)
            }
        }
        .accessibilityLabel("Continue to next step")
    }
}

// MARK: - Convenience Initializers

extension SelectionStepView where T == DaysFollowedThrough {
    init(
        title: String,
        detail: String? = nil,
        selectedOption: Binding<T?>,
        progressLabel: String? = nil,
        onContinue: @escaping () -> Void
    ) {
        self.title = title
        self.detail = detail
        self.options = DaysFollowedThrough.allCases
        self.optionTitle = { $0.title }
        self._selectedOption = selectedOption
        self.progressLabel = progressLabel
        self.onContinue = onContinue
    }
}

extension SelectionStepView where T == BlockerType {
    init(
        title: String,
        detail: String? = nil,
        selectedOption: Binding<T?>,
        progressLabel: String? = nil,
        onContinue: @escaping () -> Void
    ) {
        self.title = title
        self.detail = detail
        self.options = BlockerType.allCases
        self.optionTitle = { $0.title }
        self._selectedOption = selectedOption
        self.progressLabel = progressLabel
        self.onContinue = onContinue
    }
}

// MARK: - Previews

#Preview("Days Followed") {
    ZStack {
        Color.black.ignoresSafeArea()
        SelectionStepView<DaysFollowedThrough>(
            title: "How many days this week did you do what you said you'd do?",
            selectedOption: .constant(.twoToThree),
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
            title: "What stops you most often?",
            selectedOption: .constant(.distracted),
            onContinue: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}
