import SwiftUI

/// Reminder: a lock screen with the reminder on it, shown before the phone asks. The banner, glass
/// with the real app icon, springs up onto it 700 ms after the step arrives and lands with a thud.
/// The times under it pick when it comes; the dock's red button asks the phone and schedules it,
/// and "Not now" asks for nothing. TunnelVision's notification step.
struct ReminderStep: View {
    @Binding var time: ReminderTime
    /// The newest word, which the reminder names. Nil before the first card.
    let word: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bannerIn = false

    var body: some View {
        QuestionPage(title: OnboardingCopy.Reminder.title) {
            VStack(spacing: 14) {
                lockScreen
                    .onboardingRise(1)
                times
                    .onboardingRise(2)
            }
        }
        .task {
            guard !reduceMotion else {
                withAnimation(.easeOut(duration: 0.25)) { bannerIn = true }
                return
            }
            try? await Task.sleep(for: .milliseconds(700))
            withAnimation(LBMotion.banner) { bannerIn = true }
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            OnboardHaptic.thud.play()
        }
    }

    private var lockScreen: some View {
        VStack(spacing: 0) {
            Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(.system(size: 15, weight: .medium))
                .opacity(0.8)
                .padding(.top, 26)
            Text(time.label)
                .font(.system(size: 76, weight: .semibold))
                .tracking(-2.3)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText())
                .padding(.horizontal, 16)
            Spacer(minLength: 12)
            banner
                .padding(.horizontal, 12)
                .padding(.bottom, 18)
        }
        .foregroundStyle(Color.white)
        .frame(maxWidth: .infinity, minHeight: LBOnboard.lockHeight)
        .background(LBColor.lockScreen, in: RoundedRectangle(cornerRadius: LBOnboard.lockCorner, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: LBOnboard.lockCorner, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview: at \(time.label), LangBang says: \(Reminders.message(word: word))")
    }

    private var banner: some View {
        HStack(spacing: 11) {
            AppIconArt(size: 40)
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline) {
                    Text(OnboardingCopy.Reminder.app).font(.system(size: 14.5, weight: .semibold))
                    Spacer(minLength: 8)
                    Text(OnboardingCopy.Reminder.now).font(.system(size: 13)).opacity(0.6)
                }
                Text(Reminders.message(word: word))
                    .font(.system(size: 14.5))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .glassEffect(cornerRadius: 22, tint: LBColor.lockBanner)
        .scaleEffect(bannerIn || reduceMotion ? 1 : 0.9)
        .offset(y: bannerIn || reduceMotion ? 0 : 120)
        .opacity(bannerIn ? 1 : 0)
    }

    /// The preset times as chips, wrapped.
    private var times: some View {
        FlowLayout(spacing: LBOnboard.optionGap, lineSpacing: LBOnboard.optionGap) {
            ForEach(ReminderTime.presets, id: \.time) { preset in
                let picked = preset.time == time
                Button {
                    OnboardHaptic.tick.play()
                    withAnimation(LBMotion.onboard) { time = preset.time }
                } label: {
                    Text(preset.time.label)
                        .font(.system(size: 15, weight: picked ? .semibold : .medium))
                        .monospacedDigit()
                        .foregroundStyle(LBColor.paperInk)
                        .padding(.horizontal, 16)
                        .frame(height: 40)
                        .background(picked ? LBColor.paperPicked : LBColor.paperCard, in: Capsule())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("\(preset.moment), \(preset.time.label)")
                .accessibilityAddTraits(picked ? .isSelected : [])
                .accessibilityIdentifier("reminder-\(preset.time.hour)")
            }
        }
        .frame(maxWidth: .infinity)
    }
}
