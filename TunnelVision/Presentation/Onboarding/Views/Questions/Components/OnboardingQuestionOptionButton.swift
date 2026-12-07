import SwiftUI

/// Design source of truth for selectable onboarding answer buttons.
struct OnboardingQuestionOptionButton: View {
    let iconName: String?
    let title: String
    let isSelected: Bool
    /// The curve the selection changes on. The first-run variants pass `.snappy`.
    var animation: Animation = .easeInOut(duration: 0.18)
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : animation) {
                action()
            }
        } label: {
            HStack(alignment: .center, spacing: 14) {
                if let iconName {
                    Image(systemName: iconName)
                        .font(.system(size: 19, weight: .semibold))
                        .frame(width: 24, height: 24)
                        .foregroundStyle(isSelected ? Color.black.opacity(0.82) : Color.white.opacity(0.34))
                }

                Text(title)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(isSelected ? Color.black.opacity(0.9) : Color.white.opacity(0.9))
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)

                Spacer(minLength: 8)

                Image(systemName: "checkmark")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Color.black.opacity(0.9))
                    .opacity(isSelected ? 1 : 0)
                    .frame(width: 24, height: 24)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
            .background {
                RoundedRectangle(cornerRadius: DSDimensions.cornerRadiusMd, style: .continuous)
                    .fill(backgroundFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: DSDimensions.cornerRadiusMd, style: .continuous)
                            .stroke(borderColor, lineWidth: 1.2)
                    }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var backgroundFill: AnyShapeStyle {
        if isSelected {
            return AnyShapeStyle(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.96),
                        Color(red: 0.72, green: 0.80, blue: 0.97, opacity: 0.92)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
        } else {
            return AnyShapeStyle(Color.black.opacity(0.18))
        }
    }

    private var borderColor: Color {
        if isSelected {
            return Color.white.opacity(0.22)
        } else {
            return Color.white.opacity(0.12)
        }
    }
}
