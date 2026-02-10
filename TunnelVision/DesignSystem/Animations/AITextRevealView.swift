import SwiftUI

/// Reveals AI-generated text word-by-word with a smooth fade + slight lift effect.
/// Uses a safe progressive string update to avoid unstable custom layout behavior in previews.
struct AITextRevealView: View {
    // MARK: - Public Properties

    let fullText: String
    let font: Font
    let color: Color
    let wordDelay: Double
    let onComplete: (() -> Void)?

    // MARK: - State

    @State private var revealedCount = 0

    // MARK: - Derived Values

    private var words: [String] {
        fullText.split(separator: " ").map(String.init)
    }

    private var revealedText: String {
        guard !words.isEmpty else { return "" }
        return words.prefix(max(0, min(revealedCount, words.count))).joined(separator: " ")
    }

    private var isRunningInPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    // MARK: - Init

    init(
        _ text: String,
        font: Font = .body,
        color: Color = .white,
        wordDelay: Double = 0.04,
        onComplete: (() -> Void)? = nil
    ) {
        self.fullText = text
        self.font = font
        self.color = color
        self.wordDelay = wordDelay
        self.onComplete = onComplete
    }

    // MARK: - Body

    var body: some View {
        Group {
            if isRunningInPreview {
                Text(fullText)
                    .font(font)
                    .foregroundStyle(color)
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(revealedText)
                    .font(font)
                    .foregroundStyle(color)
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(revealedCount == 0 ? 0 : 1)
                    .blur(radius: revealedCount == words.count ? 0 : 0.8)
                    .offset(y: revealedCount == words.count ? 0 : 2)
                    .animation(.easeOut(duration: 0.2), value: revealedCount)
                    .task(id: fullText) {
                        await revealWords()
                    }
            }
        }
    }

    // MARK: - Private

    @MainActor
    private func revealWords() async {
        revealedCount = 0

        guard !words.isEmpty else {
            onComplete?()
            return
        }

        let delayNanoseconds = UInt64(max(0.0, wordDelay) * 1_000_000_000)

        for index in 1...words.count {
            guard !Task.isCancelled else { return }

            if delayNanoseconds > 0 {
                try? await Task.sleep(nanoseconds: delayNanoseconds)
                guard !Task.isCancelled else { return }
            }

            revealedCount = index
        }

        onComplete?()
    }
}
