import SwiftUI

enum NewHabitDiscoveryPresentationStyle: Equatable {
    case sheet
    case onboarding
}

enum DiscoveryMetrics {
    static let horizontalPadding: CGFloat = 20
}

struct DiscoveryNavigationChromeModifier: ViewModifier {
    let presentationStyle: NewHabitDiscoveryPresentationStyle

    func body(content: Content) -> some View {
        content
            .navigationTitle(presentationStyle == .sheet ? "New Habit" : "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarTitleDisplayMode(.inline)
    }
}

struct OnboardingDiscoveryHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pick your first habit")
                .font(.title.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("Start with something small you can actually keep.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.72))
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct StandardSearchModifier: ViewModifier {
    let isEnabled: Bool
    @Binding var text: String

    func body(content: Content) -> some View {
        if isEnabled {
            content.searchable(
                text: $text,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Find or create custom habit"
            )
        } else {
            content
        }
    }
}

struct OnboardingDiscoverySearchField: View {
    @Binding var text: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)

        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.body.weight(.medium))
                .foregroundStyle(.white.opacity(0.52))

            TextField("Find or create custom habit", text: $text)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled(false)
                .foregroundStyle(.white)
                .tint(.white)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.42))
                }
                .accessibilityLabel("Clear search")
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
        .modifier(OnboardingDiscoverySearchBackground(shape: shape))
    }
}

struct CategoryChipBackground: View {
    let isSelected: Bool

    var body: some View {
        let shape = Capsule(style: .continuous)

        if #available(iOS 26.0, *) {
            shape
                .fill(isSelected ? Color.white.opacity(0.10) : Color.white.opacity(0.04))
                .glassEffect(.regular, in: shape)
        } else {
            shape
                .fill(isSelected ? Color.white.opacity(0.10) : Color.white.opacity(0.06))
                .background(.ultraThinMaterial, in: shape)
        }
    }
}

private struct OnboardingDiscoverySearchBackground<S: Shape>: ViewModifier {
    let shape: S

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .background(
                    shape
                        .fill(Color.white.opacity(0.05))
                        .glassEffect(.regular, in: shape)
                )
                .overlay(
                    shape
                        .stroke(Color.white.opacity(0.08), lineWidth: 0.75)
                )
        } else {
            content
                .background(
                    shape
                        .fill(Color.white.opacity(0.08))
                        .background(.ultraThinMaterial, in: shape)
                )
                .overlay(
                    shape
                        .stroke(Color.white.opacity(0.08), lineWidth: 0.75)
                )
        }
    }
}
