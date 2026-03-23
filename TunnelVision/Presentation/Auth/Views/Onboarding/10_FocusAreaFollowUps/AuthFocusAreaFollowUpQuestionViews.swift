import SwiftUI

/// Follow-up question screens for each Q5 focus area.

struct ExerciseGoalsQuestionView: View {
    @Binding var selectedOptions: Set<ExerciseGoalOption>
    var onContinue: () -> Void

    var body: some View {
        FocusAreaMultiChoiceStepView(
            categoryTitle: "Exercise and movement",
            categoryColor: Color(red: 0.69, green: 0.91, blue: 0.16),
            questionTitle: "What are your\nexercise goals?",
            options: ExerciseGoalOption.allCases,
            optionTitle: { $0.title },
            selectedOptions: $selectedOptions,
            onContinue: onContinue
        )
    }
}

struct DietNutritionGoalsQuestionView: View {
    @Binding var selectedOptions: Set<DietNutritionGoalOption>
    var onContinue: () -> Void

    var body: some View {
        FocusAreaMultiChoiceStepView(
            categoryTitle: "Diet and nutrition",
            categoryColor: Color(red: 1.0, green: 0.8, blue: 0.07),
            questionTitle: "What are your eating or\nnutrition goals?",
            options: DietNutritionGoalOption.allCases,
            optionTitle: { $0.title },
            selectedOptions: $selectedOptions,
            onContinue: onContinue
        )
    }
}

struct SleepChallengesQuestionView: View {
    @Binding var selectedOptions: Set<SleepChallengeOption>
    var onContinue: () -> Void

    var body: some View {
        FocusAreaMultiChoiceStepView(
            categoryTitle: "Sleep",
            categoryColor: Color(red: 0.74, green: 0.44, blue: 1.0),
            questionTitle: "What sleep challenges\ndo you face?",
            options: SleepChallengeOption.allCases,
            optionTitle: { $0.title },
            selectedOptions: $selectedOptions,
            onContinue: onContinue
        )
    }
}

struct MindfulnessTechniqueQuestionView: View {
    @Binding var selectedOption: MindfulnessTechniqueOption?
    var onContinue: () -> Void

    var body: some View {
        FocusAreaSingleChoiceStepView(
            categoryTitle: "Mindfulness",
            categoryColor: Color(red: 0.94, green: 0.37, blue: 1.0),
            questionTitle: "Which mindfulness\ntechnique appeals to\nyou most?",
            options: MindfulnessTechniqueOption.allCases,
            optionTitle: { $0.title },
            selectedOption: $selectedOption,
            onContinue: onContinue
        )
    }
}

struct FocusScreenHabitsGoalQuestionView: View {
    @Binding var selectedOption: FocusScreenGoalOption?
    var onContinue: () -> Void

    var body: some View {
        FocusAreaSingleChoiceStepView(
            categoryTitle: "Focus and screen time",
            categoryColor: Color(red: 0.03, green: 0.95, blue: 0.91),
            questionTitle: "What goal feels most\nimportant for your\nfocus and screen\nhabits?",
            options: FocusScreenGoalOption.allCases,
            optionTitle: { $0.title },
            selectedOption: $selectedOption,
            onContinue: onContinue
        )
    }
}

struct AddictiveBehaviorsReduceQuestionView: View {
    @Binding var selectedOptions: Set<AddictiveBehaviorOption>
    var onContinue: () -> Void

    var body: some View {
        FocusAreaMultiChoiceStepView(
            categoryTitle: "Curbing addictive behaviors",
            categoryColor: Color(red: 1.0, green: 0.26, blue: 0.53),
            questionTitle: "Which of the following\ndo you aim to reduce?",
            options: AddictiveBehaviorOption.allCases,
            optionTitle: { $0.title },
            selectedOptions: $selectedOptions,
            onContinue: onContinue
        )
    }
}

// MARK: - Shared Step Shells

private struct FocusAreaMultiChoiceStepView<Option: Identifiable & Hashable>: View {
    let categoryTitle: String
    let categoryColor: Color
    let questionTitle: String
    let options: [Option]
    let optionTitle: (Option) -> String
    @Binding var selectedOptions: Set<Option>
    var onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            FocusAreaPromptHeader(
                categoryTitle: categoryTitle,
                categoryColor: categoryColor,
                questionTitle: questionTitle
            )

            VStack(spacing: 12) {
                ForEach(options) { option in
                    OnboardingQuestionOptionButton(
                        iconName: nil,
                        title: optionTitle(option),
                        isSelected: selectedOptions.contains(option)
                    ) {
                        toggle(option)
                    }
                }
            }

            Spacer()
            continueButton(isEnabled: !selectedOptions.isEmpty, onContinue: onContinue)
        }
    }

    private func toggle(_ option: Option) {
        if selectedOptions.contains(option) {
            selectedOptions.remove(option)
        } else {
            selectedOptions.insert(option)
        }
    }
}

private struct FocusAreaSingleChoiceStepView<Option: Identifiable & Equatable>: View {
    let categoryTitle: String
    let categoryColor: Color
    let questionTitle: String
    let options: [Option]
    let optionTitle: (Option) -> String
    @Binding var selectedOption: Option?
    var onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            FocusAreaPromptHeader(
                categoryTitle: categoryTitle,
                categoryColor: categoryColor,
                questionTitle: questionTitle
            )

            VStack(spacing: 12) {
                ForEach(options) { option in
                    OnboardingQuestionOptionButton(
                        iconName: nil,
                        title: optionTitle(option),
                        isSelected: selectedOption?.id == option.id
                    ) {
                        selectedOption = option
                    }
                }
            }

            Spacer()
            continueButton(isEnabled: selectedOption != nil, onContinue: onContinue)
        }
    }
}

private struct FocusAreaPromptHeader: View {
    let categoryTitle: String
    let categoryColor: Color
    let questionTitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(categoryTitle)
                .font(.headline.weight(.semibold))
                .foregroundStyle(categoryColor)

            Text(questionTitle)
                .font(.title.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

@ViewBuilder
private func continueButton(isEnabled: Bool, onContinue: @escaping () -> Void) -> some View {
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

// MARK: - Previews

@ViewBuilder
private func authFollowUpPreviewContainer<Content: View>(
    @ViewBuilder _ content: () -> Content
) -> some View {
    ZStack(alignment: .top) {
        FluidAuroraBackground()

        content()
            .padding(.horizontal, 20)
            .padding(.top, 108)
    }
    .preferredColorScheme(.dark)
}

#Preview("Exercise Follow-Up") {
    authFollowUpPreviewContainer {
        ExerciseGoalsQuestionView(
            selectedOptions: .constant(Set([.buildMuscle])),
            onContinue: {}
        )
    }
}

#Preview("Diet Follow-Up") {
    authFollowUpPreviewContainer {
        DietNutritionGoalsQuestionView(
            selectedOptions: .constant(Set([.fewerCalories])),
            onContinue: {}
        )
    }
}

#Preview("Sleep Follow-Up") {
    authFollowUpPreviewContainer {
        SleepChallengesQuestionView(
            selectedOptions: .constant(Set([.wakeTooEarly, .stillTired])),
            onContinue: {}
        )
    }
}

#Preview("Mindfulness Follow-Up") {
    authFollowUpPreviewContainer {
        MindfulnessTechniqueQuestionView(
            selectedOption: .constant(.journaling),
            onContinue: {}
        )
    }
}

#Preview("Focus Follow-Up") {
    authFollowUpPreviewContainer {
        FocusScreenHabitsGoalQuestionView(
            selectedOption: .constant(.reduceSocialMedia),
            onContinue: {}
        )
    }
}

#Preview("Addictive Behaviors Follow-Up") {
    authFollowUpPreviewContainer {
        AddictiveBehaviorsReduceQuestionView(
            selectedOptions: .constant(Set([.socialMedia, .pornography])),
            onContinue: {}
        )
    }
}
