import SwiftUI

private struct ScrollOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct VisionIdentityView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPreset: String? = nil
    var onAddOwn: (() -> Void)? = nil

    private let chipBackground = Color(red: 0.14618, green: 0.14662, blue: 0.15795)
    @State private var showTopBlur: Bool = false
    @State private var initialGlobalY: CGFloat? = nil
    @State private var navigateAddOwn: Bool = false
    // Navigation to HabitCreationView
    @State private var navigateToHabit: Bool = false
    @State private var draftForNav: HabitDraft? = nil

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 32.0) {
                        // Track scroll offset for top bar appearance
                        GeometryReader { geo in
                            Color.clear
                                .preference(key: ScrollOffsetPreferenceKey.self,
                                            value: geo.frame(in: .global).minY)
                        }
                        .frame(height: 1)
                        // Title removed per latest design
                        Spacer(minLength: 0)

                        // Sections
                        VStack(alignment: .leading, spacing: 16.0) {
                            section(title: "Fitness & Health", rows: [
                                ["🏃 Run", "🏋️ Gym", "🧘 Stretch"],
                                ["🚶 Walk", "🚿 Cold shower"],
                                ["🥗 Eat clean", "🛌 Sleep early"]
                            ])

                            section(title: "Mind & Focus", rows: [
                                ["📚 Read", "🧘 Meditate", "📓 Journal"],
                                ["🎯 Focus"]
                            ])

                            section(title: "Content & Creation", rows: [
                                ["🎥 Film", "📷 Post", "🎬 Edit"],
                                ["🧪 Create", "🎨 Design"]
                            ])

                            section(title: "Faith & Spiritual", rows: [
                                ["🙏 Pray", "📖 Bible", "✝️ Church"]
                            ])

                            section(title: "Learn & Work", rows: [
                                ["💻 Code", "🧠 Study", "✍️ Write"],
                                ["🧪 Build"]
                            ])

                            section(title: "Social & Personal", rows: [
                                ["☕ Talk", "🤝 Meet someone"],
                                ["👀 Compliment"]
                            ])

                            section(title: "Personal Growth", rows: [
                                ["🔒 Lock in", "🧘 Monk mode"],
                                ["💡 Brain dump", "✅ Finish task"]
                            ])
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 200.0)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16.0)
                    .padding(.top, 8.0)
                }
                .coordinateSpace(name: "vision_scroll")
                .onPreferenceChange(ScrollOffsetPreferenceKey.self) { _ in }

                // Bottom gradient + pinned button
                VStack {
                    Spacer()
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: 160)
                        .overlay(
                            Button(action: {
                                draftForNav = HabitDraft()
                                navigateToHabit = true
                            }) {
                                Text("Add Custom Habit")
                                    .font(.headline)
                                    .foregroundStyle(.black)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(Color.white)
                                    .clipShape(Capsule())
                                    .padding(.horizontal, 16)
                            }
                            .padding(.bottom, 44)
                        )
                }
                .ignoresSafeArea()
                .background(
                    NavigationLink(isActive: $navigateToHabit) {
                        if let draft = draftForNav {
                            HabitCreationView(viewModel: HabitCreationViewModel(
                                habitService: SupabaseManager.shared.habitsService,
                                initial: draft
                            ))
                        } else {
                            EmptyView()
                        }
                    } label: { EmptyView() }
                    .hidden()
                )
            }
            .navigationTitle("New Habit")
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    // MARK: - UI Builders

    private func section(title: String, rows: [[String]]) -> some View {
        VStack(alignment: .leading, spacing: 8.0) {
            Text(title)
                .font(.system(.footnote))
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
        let (emoji, label) = splitEmojiAndText(from: text)
        let isSelected = selectedPreset == text
        return Button(action: {
            selectedPreset = text
            draftForNav = makeDraft(for: text)
            navigateToHabit = true
        }) {
            HStack(spacing: 6) {
                if let emoji { Text(emoji) }
                Text(label)
            }
            .foregroundColor(.white)
            .padding(.horizontal, 12.0)
            .padding(.vertical, 8.0)
            .frame(height: 37.0, alignment: .center)
            .background(chipBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 8.0, style: .circular)
                    .stroke(isSelected ? Color.white.opacity(0.6) : Color.clear, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8.0, style: .circular))
        }
        .buttonStyle(.plain)
    }

    private func splitEmojiAndText(from input: String) -> (emoji: String?, label: String) {
        // Expect formats like "🍀 Run" or just "Run"
        let parts = input.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        guard let first = parts.first else { return (nil, input) }
        if first.unicodeScalars.contains(where: { $0.properties.isEmoji || $0.properties.isEmojiPresentation }) {
            let label = parts.count > 1 ? String(parts[1]) : ""
            return (String(first), label)
        }
        return (nil, input)
    }

    // Create a HabitDraft from a preset chip
    private func makeDraft(for preset: String) -> HabitDraft {
        let parsed = splitEmojiAndText(from: preset)
        let title = parsed.label
        let emoji = parsed.emoji
        let normalized = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        // Defaults
        var draft = HabitDraft(
            name: title,
            emoji: emoji,
            type: .track,
            selectedDays: Set(1...7),
            reminderOn: false,
            reminderAt: nil,
            visionId: nil,
            visionTag: nil,
            fromTime: nil,
            toTime: nil,
            goalEnabled: true,
            goalValue: 1,
            goalUnit: "times",
            durationSeconds: nil
        )

        func setTimer(_ minutes: Int) { draft.type = .timer; draft.durationSeconds = minutes * 60 }
        func setSchedule() { draft.type = .schedule; draft.fromTime = nil; draft.toTime = nil }

        switch normalized {
        // Timer presets
        case "read": setTimer(20)
        case "meditate": setTimer(10)
        case "study": setTimer(45)
        case "code": setTimer(60)
        case "write": setTimer(30)

        // Schedule presets
        case "sleep early", "walk", "stretch", "cold shower": setSchedule()

        // Track by default – already set above
        default: break
        }
        return draft
    }
}

#Preview {
    VisionIdentityView()
}
