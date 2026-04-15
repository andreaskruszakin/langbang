import SwiftUI

/// Generic multi-choice selection screen for onboarding questions.
struct MultiSelectionStepView<T: Identifiable & Hashable>: View {
    let title: String
    var helperText: String? = nil
    let options: [T]
    let optionTitle: (T) -> String
    let optionIcon: (T) -> String?
    @Binding var selectedOptions: Set<T>
    var maxSelections: Int? = nil
    var scrollableOptions: Bool = false
    var onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            header
            optionsContent
            primaryCTA
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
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
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private var optionsContent: some View {
        if scrollableOptions {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    ForEach(options) { option in
                        optionRow(option)
                    }
                }
                .padding(.top, 24)
                .padding(.bottom, 40)
            }
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.0),
                        .init(color: .white.opacity(0.35), location: 0.07),
                        .init(color: .white, location: 0.16),
                        .init(color: .white, location: 0.84),
                        .init(color: .white.opacity(0.35), location: 0.93),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        } else {
            VStack(spacing: 12) {
                ForEach(options) { option in
                    optionRow(option)
                }
            }

            Spacer()
        }
    }

    private func optionRow(_ option: T) -> some View {
        let isSelected = selectedOptions.contains(option)
        return OnboardingQuestionOptionButton(
            iconName: optionIcon(option),
            title: optionTitle(option),
            isSelected: isSelected
        ) {
            toggle(option)
        }
    }

    private func toggle(_ option: T) {
        if selectedOptions.contains(option) {
            selectedOptions.remove(option)
            return
        }

        if let maxSelections, selectedOptions.count >= maxSelections {
            return
        }

        selectedOptions.insert(option)
    }

    private var primaryCTA: some View {
        let isEnabled = selectedOptions.isEmpty == false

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
