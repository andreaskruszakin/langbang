import SwiftUI
import Observation
import UIKit

@MainActor
struct HabitInspirationView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: HabitInspirationViewModel
    private let onSelectHabit: ((HabitDraft) -> Void)?
    @State private var isKeyboardVisible = false
    @State private var maskTimer: Float = 0.0
    @State private var gradientSpeed: Float = 0.03
    @State private var loadingTask: Task<Void, Never>?
    @SwiftUI.FocusState private var isPromptFocused: Bool
    @State private var visiblePlaceholderCards: Int = 0

    @State private var resultTextVisible = false

    // MARK: - Init

    init(
        factory: PresentationDependencyFactory,
        onSelectHabit: ((HabitDraft) -> Void)? = nil
    ) {
        _viewModel = State(initialValue: factory.habits.makeHabitInspirationViewModel())
        self.onSelectHabit = onSelectHabit
    }

    // MARK: - Body

    var body: some View {
        @Bindable var viewModel = viewModel
        ZStack {
            NavigationStack {
                VStack(alignment: .leading, spacing: 20) {
                    content
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .simultaneousGesture(
                    TapGesture().onEnded { isPromptFocused = false }
                )
                .navigationTitle("Get inspired")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(action: { dismiss() }) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 14, weight: .bold))
                        }
                    }
                }
            }

            if viewModel.phase == .loading {
                InspirationLoadingView(maskTimer: $maskTimer, gradientSpeed: $gradientSpeed)
                    .transition(.opacity.animation(.easeInOut(duration: 0.5)))
                    .zIndex(1) // Ensure it stays on top during transition
            }
        }
        .safeAreaInset(edge: .bottom) {
            if viewModel.phase == .prompt {
                promptBar
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            isPromptFocused = true
            if viewModel.phase == .loading { startLoadingTimer() }
        }
        .onChange(of: viewModel.phase, initial: false) { _, newValue in
            if newValue == .loading {
                startLoadingTimer()
                resultTextVisible = false
            } else {
                stopLoadingTimer()
            }
        }
        .onDisappear { stopLoadingTimer() }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardVisible = false
        }
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .prompt:
            promptState
        case .loading:
            loadingState
        case .results:
            resultsState
        }
    }

    // MARK: - States

    private var promptState: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: "apple.intelligence")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(
                    LinearGradient(colors: [.white, .gray], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .frame(width: 48, height: 48)

            Text("What would you like to focus on?")
                .font(.system(.title2, weight: .semibold))
                .foregroundStyle(.white)

            Text("Use Apple Intelligence to get habit ideas — completely private and processed locally on your device.")
                .font(.system(.callout, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
        }
    }

    private var resultsState: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let message = viewModel.availabilityMessage {
                Text(message)
                    .font(.system(.callout, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
            }

            Text("Tap a habit to adjust details and add it.")
                .font(.system(.callout, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))
                .blur(radius: resultTextVisible ? 0 : 6)
                .opacity(resultTextVisible ? 1 : 0)
                .scaleEffect(resultTextVisible ? 1 : 0.98)
                .onAppear {
                    withAnimation(.easeOut(duration: 0.8)) {
                        resultTextVisible = true
                    }
                }

            VStack(spacing: 12) {
                ForEach(viewModel.suggestions) { suggestion in
                    suggestionCard(suggestion)
                }
            }
        }
    }

    // MARK: - Components

    private var loadingState: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Tap a habit to adjust details and add it.")
                .font(.system(.callout, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))
                .opacity(0) // Hidden but takes up space to match results layout

            VStack(spacing: 12) {
                ForEach(Array(viewModel.suggestions.enumerated()), id: \.element.id) { index, suggestion in
                    suggestionCard(suggestion)
                        .opacity(visiblePlaceholderCards > index ? 1 : 0)
                        .offset(y: visiblePlaceholderCards > index ? 0 : 16)
                        .scaleEffect(visiblePlaceholderCards > index ? 1 : 0.96)
                }
            }
        }
        .onAppear { startPlaceholderAnimation() }
        .onDisappear { visiblePlaceholderCards = 0 }
    }

    // MARK: - Animation

    private func startPlaceholderAnimation() {
        visiblePlaceholderCards = 0
        // Use viewModel.suggestions.count or fallback to 4
        let count = max(viewModel.suggestions.count, 4)
        for i in 0..<count {
            let delay = Double(i) * 0.4 + 0.5 // Slower, more deliberate "generation"
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(delay))
                withAnimation(.easeOut(duration: 0.5)) {
                    if visiblePlaceholderCards == i {
                        visiblePlaceholderCards = i + 1
                    }
                }
            }
        }
    }

    private func suggestionCard(_ suggestion: HabitInspirationSuggestion) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(suggestion.emoji)
                .font(.system(size: 20))

            VStack(alignment: .leading, spacing: 6) {
                Text(suggestion.title)
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(.white)
                Text(suggestion.detail)
                    .font(.system(.footnote, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .circular)
                .stroke(.quaternary)
        }
        .glassCard(cornerRadius: 22, tint: CardTokens.glassTintStrong, style: .interactive)
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .circular))
        .onTapGesture {
            let draft = viewModel.makeDraft(for: suggestion)
            onSelectHabit?(draft)
        }
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - Prompt Bar

    private var promptBar: some View {
        HStack(spacing: 12) {
            TextField("E.g., Improve wellbeing", text: $viewModel.prompt)
                .font(.system(.callout, weight: .semibold))
                .foregroundStyle(.white)
                .tint(.yellow)
                .submitLabel(.send)
                .focused($isPromptFocused)
                .onSubmit {
                    viewModel.submitPrompt()
                    isPromptFocused = false
                }

            Button(action: {
                viewModel.submitPrompt()
                isPromptFocused = false
            }) {
                Image(systemName: "arrow.up.circle")
                    .font(.system(size: 24, weight: .regular))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 1, green: 0.61, blue: 0.15, opacity: 1),
                                Color(red: 0.95, green: 0.27, blue: 0.46, opacity: 1),
                                Color(red: 0.4, green: 0.74, blue: 0.92, opacity: 1)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.canPrompt || viewModel.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .opacity(viewModel.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : 1)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .modifier(PromptBarGlassModifier())
        .intelligenceGlow(
            spread: 6,
            blur: 10,
            opacity: 0.2,
            shape: RoundedRectangle(cornerRadius: 38, style: .continuous)
        )
    }

    // MARK: - Loading Timer

    private func startLoadingTimer() {
        guard loadingTask == nil else { return }
        let speed: Float = 0.03
        loadingTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(10))
                maskTimer += speed
            }
        }
    }

    private func stopLoadingTimer() {
        loadingTask?.cancel()
        loadingTask = nil
    }

}

private struct PromptBarGlassModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(Color(red: 0.11, green: 0.11, blue: 0.11)).interactive())
        } else {
            content.glassEffect(cornerRadius: 38, tint: Color.white.opacity(0.06), isInteractive: true)
        }
    }
}

// MARK: - Shimmer Effect

private struct InspirationShimmerEffect: ViewModifier {
    @State private var phase: CGFloat = -1.5

    func body(content: Content) -> some View {
        content
            .overlay(shimmerOverlay(content: content))
    }

    private func shimmerOverlay(content: Content) -> some View {
        GeometryReader { geometry in
            LinearGradient(
                colors: [
                    .clear,
                    .white.opacity(0.08),
                    .white.opacity(0.2),
                    .white.opacity(0.08),
                    .clear
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: geometry.size.width * 2)
            .offset(x: geometry.size.width * phase)
            .onAppear {
                phase = -1.5
                withAnimation(
                    .linear(duration: 1.8)
                        .repeatForever(autoreverses: false)
                ) {
                    phase = 1.5
                }
            }
        }
        .mask(content)
    }
}

private extension View {
    func shimmer() -> some View {
        modifier(InspirationShimmerEffect())
    }
}

@MainActor
private struct HabitInspirationPreview: View {
    let factory = MockAppContainer()
    var body: some View {
        HabitInspirationView(factory: factory, onSelectHabit: { _ in })
            .preferredColorScheme(.dark)
            .withAppContainer(factory)
    }
}

#Preview {
    HabitInspirationPreview()
}
