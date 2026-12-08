import SwiftUI

/// "Your plan": everything the learner picked, read back as one plan, and how the method works.
/// TunnelVision's starter plan beat, without numbers we can't stand behind: the proof is what the
/// method does, not how many people use it.
struct PlanStep: View {
    let language: String
    let level: Level
    let reasons: [LearningReason]
    let topics: [String]
    /// The topics inside a sentence, from `AppModel.topicPhrase`.
    let about: String?
    let goal: DailyGoal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                StepHeading(title: "Here's your plan",
                            subtitle: "\(goal.clips) clips of \(language) a day, about \(about ?? "what you like").")
                VStack(spacing: 0) {
                    fact("Learning", language)
                    fact("Level", level.title)
                    if !reasons.isEmpty { fact("For", reasons.map(\.title).joined(separator: ", ")) }
                    fact("Watching", topics.joined(separator: ", "))
                    fact("Every day", "\(goal.clips) clips, \(goal.detail.split(separator: ",")[0].lowercased())", last: true)
                }
                .padding(.horizontal, 16)
                .background(LBColor.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(LBColor.hairline))
                .opacity(shown ? 1 : 0)
                .offset(y: shown || reduceMotion ? 0 : 12)

                VStack(alignment: .leading, spacing: 14) {
                    Text("How it works")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(LBColor.text)
                    step(1, "Each clip is one real sentence, about four seconds long.")
                    step(2, "One word in it is new to you. Tap it to see what it means right there.")
                    step(3, "Save it, and it comes back inside later clips until you know it without help.")
                    Text("Meeting a word again in new sentences, spread over days, is what makes it stick. That's the whole method.")
                        .font(.system(size: 14))
                        .foregroundStyle(LBColor.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
                .opacity(shown ? 1 : 0)
                .offset(y: shown || reduceMotion ? 0 : 12)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .onAppear { withAnimation(LBMotion.arrive.delay(0.12)) { shown = true } }
        .accessibilityIdentifier("plan")
    }

    /// A property row: the label in the second gray, the value in near-white, a hairline under it.
    private func fact(_ label: String, _ value: String, last: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(LBColor.textMuted)
                .frame(width: 92, alignment: .leading)
            Text(value)
                .font(.system(size: 15))
                .foregroundStyle(LBColor.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 13)
        .overlay(alignment: .bottom) {
            if !last { Rectangle().fill(LBColor.hairline).frame(height: 1) }
        }
        .accessibilityElement(children: .combine)
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(LBColor.text)
                .frame(width: 26, height: 26)
                .background(Color.white.opacity(0.1), in: Circle())
            Text(text)
                .padding(.top, 3)
                .font(LBFont.body)
                .foregroundStyle(LBColor.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The reminder offer, TunnelVision's notification beat: what the notification will say, a time,
/// and the reason. The phone's permission prompt only shows if the learner says yes.
struct ReminderStep: View {
    @Binding var time: ReminderTime
    let about: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                StepHeading(title: "Want a daily reminder?",
                            subtitle: "One notification a day at the time you pick, so a few clips become a habit. Your phone asks you to allow it first.")
                preview
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(ReminderTime.presets, id: \.time) { preset in
                        chip(preset.moment, preset.time)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : LBMotion.arrive.delay(0.35)) { arrived = true }
        }
    }

    /// A lock screen with the notification as it will read.
    private var preview: some View {
        VStack(spacing: 18) {
            Text(time.label)
                .font(.system(size: 52, weight: .semibold))
                .foregroundStyle(LBColor.text.opacity(0.55))
                .monospacedDigit()
                .contentTransition(.numericText())
            HStack(alignment: .top, spacing: 12) {
                Text("¡!")
                    .font(.system(size: 18, weight: .black))
                    .foregroundStyle(LBColor.onAccent)
                    .frame(width: 38, height: 38)
                    .background(LBColor.accent, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("LangBang")
                            .font(.system(size: 15, weight: .semibold))
                        Spacer()
                        Text("now")
                            .font(.system(size: 13))
                            .foregroundStyle(LBColor.textMuted)
                    }
                    Text(message)
                        .font(.system(size: 15))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(LBColor.text)
            }
            .padding(14)
            .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .opacity(arrived ? 1 : 0)
            .scaleEffect(arrived || reduceMotion ? 1 : 0.94)
            .offset(y: arrived || reduceMotion ? 0 : 14)
        }
        .padding(16)
        .padding(.top, 8)
        .frame(maxWidth: .infinity)
        .background(LBColor.card, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).strokeBorder(LBColor.hairline))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Preview: at \(time.label), LangBang says: \(message)")
    }

    private var message: String { Reminders.message(about: about) }

    private func chip(_ moment: String, _ value: ReminderTime) -> some View {
        let picked = value == time
        return Button {
            withAnimation(LBMotion.arrive) { time = value }
        } label: {
            VStack(spacing: 1) {
                Text(moment).font(.system(size: 14, weight: .medium))
                Text(value.label).font(.system(size: 13)).opacity(0.7)
            }
            .foregroundStyle(picked ? LBColor.onPrimary : LBColor.text)
            .padding(.horizontal, 14)
            .frame(minHeight: 50)
            .background(picked ? LBColor.primary : LBColor.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(moment), \(value.label)")
        .accessibilityAddTraits(picked ? .isSelected : [])
        .accessibilityIdentifier("reminder-\(value.hour)")
    }
}
