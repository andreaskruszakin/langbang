import SwiftUI

/// Reminder: a lock screen with the reminder on it, shown before the phone asks. The banner springs
/// on half a second after the step arrives. The times under it pick when it comes; the dock's red
/// button asks the phone and schedules it, and "Not now" asks for nothing. TunnelVision's
/// notification step.
struct ReminderStep: View {
    @Binding var time: ReminderTime
    /// The newest word, which the reminder names. Nil before the first card.
    let word: String?
    let onPick: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bannerIn = false

    var body: some View {
        OnboardingPage(title: OnboardingCopy.Reminder.title, subtitle: OnboardingCopy.Reminder.subtitle) {
            VStack(spacing: 14) {
                lockScreen
                times
            }
        }
        .task {
            guard !reduceMotion else {
                withAnimation(.easeOut(duration: 0.25)) { bannerIn = true }
                return
            }
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(LBMotion.banner) { bannerIn = true }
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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview: at \(time.label), LangBang says: \(Reminders.message(word: word))")
    }

    private var banner: some View {
        HStack(spacing: 11) {
            BangMark(size: 20, color: LBColor.onAccent)
                .frame(width: 40, height: 40)
                .background(LBColor.accent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
        .background(LBColor.lockBanner, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .scaleEffect(bannerIn || reduceMotion ? 1 : 0.94)
        .offset(y: bannerIn || reduceMotion ? 0 : 24)
        .opacity(bannerIn ? 1 : 0)
    }

    /// The preset times as chips, wrapped.
    private var times: some View {
        FlowLayout(spacing: LBOnboard.optionGap, lineSpacing: LBOnboard.optionGap) {
            ForEach(ReminderTime.presets, id: \.time) { preset in
                let picked = preset.time == time
                Button {
                    onPick()
                    withAnimation(LBMotion.arrive) { time = preset.time }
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
