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

    private let chipBackground = Color(red: 0.14618, green: 0.14662, blue: 0.15795)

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
            let draft = makeDraft(for: text)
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

    // MARK: - Draft Configuration
    
    /// Creates a pre-configured HabitDraft based on the selected preset
    private func makeDraft(for preset: String) -> HabitDraft {
        let parsed = splitEmojiAndText(from: preset)
        let title = parsed.label
        let emoji = parsed.emoji
        let normalized = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        // Start with a base draft
        var draft = HabitDraft(
            name: title,
            emoji: emoji,
            type: .track,
            selectedDays: Set(1...7), // Default: daily
            reminderOn: false,
            reminderAt: nil,
            visionId: nil,
            visionTag: nil,
            fromTime: nil,
            toTime: nil,
            goalEnabled: false,
            goalValue: 1,
            goalUnit: "times",
            durationSeconds: nil
        )

        // Helper functions
        func setTimer(_ minutes: Int, days: Set<Int> = Set(1...7)) {
            draft.type = .timer
            draft.durationSeconds = minutes * 60
            draft.selectedDays = days
        }
        
        func setSchedule(from: (Int, Int), to: (Int, Int), days: Set<Int> = Set(1...7)) {
            draft.type = .schedule
            draft.fromTime = DateComponents(hour: from.0, minute: from.1)
            draft.toTime = DateComponents(hour: to.0, minute: to.1)
            draft.selectedDays = days
        }
        
        func setTrack(goal: Int, unit: String, days: Set<Int> = Set(1...7)) {
            draft.type = .track
            draft.goalEnabled = true
            draft.goalValue = goal
            draft.goalUnit = unit
            draft.selectedDays = days
        }
        
        func setSimpleTrack(days: Set<Int> = Set(1...7)) {
            draft.type = .track
            draft.goalEnabled = false
            draft.goalValue = 1
            draft.goalUnit = "times"
            draft.selectedDays = days
        }

        // Configure based on habit
        switch normalized {
        // TIMER HABITS
        case "read":
            setTimer(20) // 20 min reading
        case "meditate":
            setTimer(10) // 10 min meditation
        case "deep work":
            setTimer(90) // 90 min focus session
        case "code":
            setTimer(60) // 1 hour coding
        case "write":
            setTimer(30) // 30 min writing
        case "learn":
            setTimer(30) // 30 min learning
        case "create":
            setTimer(45) // 45 min creative work
        case "family time":
            setTimer(30) // 30 min quality time
            
        // SCHEDULE HABITS
        case "workout":
            setSchedule(from: (7, 0), to: (8, 0)) // 7-8 AM workout
        case "morning routine":
            setSchedule(from: (6, 30), to: (7, 30)) // 6:30-7:30 AM
        case "sleep early":
            setSchedule(from: (22, 0), to: (6, 0)) // 10 PM - 6 AM
        case "no phone before bed":
            setSchedule(from: (21, 0), to: (22, 0)) // 9-10 PM phone-free
            
        // TRACKING HABITS
        case "drink water":
            setTrack(goal: 8, unit: "cups")
        case "run":
            setSimpleTrack() // Just track completion
        case "walk":
            setTrack(goal: 10000, unit: "steps")
        case "stretch":
            setSimpleTrack()
        case "cold shower":
            setSimpleTrack()
        case "eat healthy":
            setTrack(goal: 3, unit: "meals")
        case "journal":
            setSimpleTrack()
        case "plan day":
            setSimpleTrack()
        case "clear inbox":
            setSimpleTrack()
        case "gratitude":
            setTrack(goal: 3, unit: "things")
        case "call someone":
            setSimpleTrack()
        case "connect":
            setSimpleTrack()
        case "compliment":
            setSimpleTrack()
            
        // BAD HABITS TO BREAK
        // Schedule habits - can block distracting apps!
        case "no social media":
            setSchedule(from: (9, 0), to: (17, 0)) // Block social media 9 AM - 5 PM (work hours)
        case "no binge watching":
            setSchedule(from: (22, 0), to: (6, 0)) // No streaming 10 PM - 6 AM
        case "no late eating":
            setSchedule(from: (20, 0), to: (7, 0)) // No eating 8 PM - 7 AM
            
        // Simple tracking - just mark if you avoided it
        case "no smoking":
            setSimpleTrack()
        case "no alcohol":
            setSimpleTrack()
        case "no junk food":
            setSimpleTrack()
        case "no snooze":
            setSimpleTrack()
        case "no impulse buying":
            setSimpleTrack()
            
        // Default: simple tracking
        default:
            setSimpleTrack()
        }
        
        return draft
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
