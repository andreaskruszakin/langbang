import SwiftUI

private struct ScrollOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct SuggestionsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPreset: String? = nil
    
    /// Called when user taps a suggestion - passes the pre-configured draft
    var onSelectHabit: ((HabitDraft) -> Void)?
    /// Called when back button is tapped - parent can reopen selection sheet
    var onBackToSelection: (() -> Void)?
    private let suggestionsService: SuggestionsService

    private let chipBackground = Color(red: 0.14618, green: 0.14662, blue: 0.15795)

    init(
        onSelectHabit: ((HabitDraft) -> Void)? = nil,
        onBackToSelection: (() -> Void)? = nil,
        suggestionsService: SuggestionsService = SuggestionsService()
    ) {
        self.onSelectHabit = onSelectHabit
        self.onBackToSelection = onBackToSelection
        self.suggestionsService = suggestionsService
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24.0) {
                    Spacer(minLength: 8)

                    // Sections
                    VStack(alignment: .leading, spacing: 20.0) {
                        section(title: "Health & Fitness", rows: [
                            ["🏃 Run", "🏋️ Workout", "🧘 Stretch"],
                            ["🚶 Walk", "🚿 Cold shower"],
                            ["💧 Drink water", "🛌 Sleep early"]
                        ])

                        section(title: "Mind & Focus", rows: [
                            ["📚 Read", "🧘 Meditate", "📓 Journal"],
                            ["🎯 Deep work", "🧠 Learn"]
                        ])

                        section(title: "Productivity", rows: [
                            ["💻 Code", "✍️ Write", "📝 Plan day"],
                            ["✅ Clear inbox", "🎨 Create"]
                        ])

                        section(title: "Wellness", rows: [
                            ["🙏 Gratitude", "😴 No phone before bed"],
                            ["🍎 Eat healthy", "☀️ Morning routine"]
                        ])

                        section(title: "Social", rows: [
                            ["📞 Call someone", "🤝 Connect"],
                            ["💬 Compliment", "👨‍👩‍👧 Family time"]
                        ])

                        section(title: "Habits to Break", rows: [
                            ["📵 No social media", "🚬 No smoking"],
                            ["🍺 No alcohol", "🍬 No junk food"],
                            ["😴 No snooze", "🍕 No late eating"],
                            ["📺 No binge watching"],
                            ["🛒 No impulse buying"]
                        ])
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 100.0)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16.0)
            }
            .navigationTitle("Suggestions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        onBackToSelection?()
                        dismiss()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 14, weight: .bold))
                        }
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - UI Builders

    private func section(title: String, rows: [[String]]) -> some View {
        VStack(alignment: .leading, spacing: 10.0) {
            Text(title.uppercased())
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.gray)
            ForEach(0..<rows.count, id: \.self) { r in
                HStack(alignment: .top, spacing: 8.0) {
                    ForEach(rows[r], id: \.self) { item in
                        chip(text: item)
                    }
                }
            }
        }
    }

    private func chip(text: String) -> some View {
        let chipShape = RoundedRectangle(cornerRadius: 10.0, style: .continuous)

        return Button(action: {
            selectedPreset = text
            let draft = suggestionsService.makeDraft(for: text)
            onSelectHabit?(draft)
            dismiss()
        }) {
            let (emoji, label) = splitEmojiAndText(from: text)
            HStack(spacing: 6) {
                if let emoji { Text(emoji) }
                Text(label)
                    .font(.system(size: 15, weight: .medium))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 14.0)
            .padding(.vertical, 10.0)
            .background(
                chipBackground
                    .modifier(ChipGlassIfAvailable(shape: chipShape))
                    .clipShape(chipShape)
            )
            .overlay(
                chipShape.stroke(Color.white.opacity(0.1), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func splitEmojiAndText(from input: String) -> (emoji: String?, label: String) {
        let parts = input.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        guard let first = parts.first else { return (nil, input) }
        if first.unicodeScalars.contains(where: { $0.properties.isEmoji || $0.properties.isEmojiPresentation }) {
            let label = parts.count > 1 ? String(parts[1]) : ""
            return (String(first), label)
        }
        return (nil, input)
    }
}

private struct ChipGlassIfAvailable<S: InsettableShape>: ViewModifier {
    let shape: S
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .overlay(
                    Color.clear
                        .glassEffect(
                            .regular
                                .tint(Color.black.opacity(0.3))
                                .interactive(),
                            in: shape
                        )
                )
        } else {
            content
        }
    }
}

#Preview {
    SuggestionsView()
}
