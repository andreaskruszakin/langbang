import SwiftUI

private struct SuggestionSection: Identifiable {
    let title: String
    let rows: [[String]]

    var id: String { title }
}

private let suggestionSections: [SuggestionSection] = [
    SuggestionSection(title: "Health & Fitness", rows: [
        ["🏃 Run", "🏋️ Workout", "🧘 Stretch"],
        ["🚶 Walk", "🚿 Cold shower"],
        ["💧 Drink water", "🛌 Sleep early"]
    ]),
    SuggestionSection(title: "Mind & Focus", rows: [
        ["📚 Read", "🧘 Meditate", "📓 Journal"],
        ["🎯 Deep work", "🧠 Learn"]
    ]),
    SuggestionSection(title: "Productivity", rows: [
        ["💻 Code", "✍️ Write", "📝 Plan day"],
        ["✅ Clear inbox", "🎨 Create"]
    ]),
    SuggestionSection(title: "Wellness", rows: [
        ["🙏 Gratitude", "😴 No phone before bed"],
        ["🍎 Eat healthy", "☀️ Morning routine"]
    ]),
    SuggestionSection(title: "Social", rows: [
        ["📞 Call someone", "🤝 Connect"],
        ["💬 Compliment", "👨‍👩‍👧 Family time"]
    ]),
    SuggestionSection(title: "Habits to Break", rows: [
        ["📵 No social media", "🚬 No smoking"],
        ["🍺 No alcohol", "🍬 No junk food"],
        ["😴 No snooze", "🍕 No late eating"],
        ["📺 No binge watching"],
        ["🛒 No impulse buying"]
    ])
]

struct SuggestionsCatalogView: View {
    let onSelectHabit: (HabitDraft) -> Void

    private let chipBackground = DSColors.surfaceButton

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(suggestionSections) { section in
                sectionView(section)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - UI Builders

    private func sectionView(_ section: SuggestionSection) -> some View {
        VStack(alignment: .leading, spacing: 10.0) {
            Text(section.title)
                .font(.system(.caption, weight: .medium))
                .foregroundStyle(.gray)
            ForEach(Array(section.rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 8.0) {
                    ForEach(row, id: \.self) { item in
                        chip(text: item)
                    }
                }
            }
        }
    }

    private func chip(text: String) -> some View {
        let chipShape = RoundedRectangle(cornerRadius: 10.0, style: .continuous)

        return Button(action: {
            let draft = HabitSuggestionsLogic.makeDraft(for: text)
            onSelectHabit(draft)
        }) {
            let (emoji, label) = HabitSuggestionsLogic.splitEmojiAndText(from: text)
            HStack(spacing: 6) {
                if let emoji { Text(emoji) }
                Text(label)
                    .font(.system(.subheadline, weight: .medium))
            }
            .foregroundStyle(.white)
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
}

struct SuggestionsView: View {
    @Environment(\.dismiss) private var dismiss

    /// Called when user taps a suggestion - passes the pre-configured draft
    var onSelectHabit: ((HabitDraft) -> Void)?
    /// Called when back button is tapped - parent can reopen selection sheet
    var onBackToSelection: (() -> Void)?

    var body: some View {
        NavigationStack {
            ScrollView {
                SuggestionsCatalogView { draft in
                    onSelectHabit?(draft)
                    dismiss()
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 100)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("Suggestions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        onBackToSelection?()
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .accessibilityLabel("Back")
                }
            }
        }
        .preferredColorScheme(.dark)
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
