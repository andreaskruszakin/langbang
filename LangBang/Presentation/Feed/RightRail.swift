import SwiftUI

/// The right-edge stack at thumb height: topic, replay, slow, subtitles, save sentence, share.
/// No like button on purpose; a like says little about learning.
struct RightRail: View {
    @Environment(AppModel.self) private var app
    let model: FeedViewModel
    let item: FeedViewModel.Item
    let isSlow: Bool
    let onTopic: () -> Void
    @State private var tick = 0
    @State private var shares = 0

    var body: some View {
        let sentenceSaved = app.isSentenceSaved(item.clip.id)
        VStack(spacing: 14) {
            Button(action: onTopic) {
                TopicAvatar(glyph: app.library.topic(item.clip.topic)?.glyph ?? "語")
            }
            .accessibilityLabel("Topic: \(app.library.topic(item.clip.topic)?.name ?? "")")
            .padding(.bottom, 4)

            RailButton(icon: .replay, label: "Replay", id: "rail-replay") {
                model.replay(item); tick += 1
            }
            RailButton(icon: .slow, label: "0.75×", id: "rail-slow", active: isSlow) {
                model.slow(item); tick += 1
            }
            RailButton(icon: .subtitles, label: model.subtitleMode.railLabel, id: "rail-subs",
                       dimmed: model.subtitleMode == .off) {
                withAnimation(LBMotion.press) { model.cycleSubtitles() }
                tick += 1
            }
            RailButton(icon: .line, label: sentenceSaved ? "Saved" : "Line", id: "rail-save-line", active: sentenceSaved) {
                model.toggleSentence(item); tick += 1
            }
            ShareLink(item: model.shareText(item.clip)) {
                RailLabel(icon: .share, label: "Share", active: false, presses: shares)
            }
            .simultaneousGesture(TapGesture().onEnded { model.logShare(item); shares += 1 })
            .accessibilityIdentifier("rail-share")
        }
        .sensoryFeedback(.impact(weight: .light), trigger: tick) { _, _ in Haptics.isEnabled }
    }
}

private struct TopicAvatar: View {
    let glyph: String

    var body: some View {
        Text(glyph)
            .font(LBFont.japanese(21, weight: .bold))
            .foregroundStyle(LBColor.onPrimary)
            .frame(width: 48, height: 48)
            .background(LBColor.primary, in: Circle())
    }
}

private struct RailButton: View {
    let icon: LBIcon
    let label: String
    let id: String
    var active = false
    var dimmed = false
    let action: () -> Void
    @State private var presses = 0

    var body: some View {
        Button {
            presses += 1
            action()
        } label: {
            RailLabel(icon: icon, label: label, active: active, dimmed: dimmed, presses: presses)
        }
        .buttonStyle(RailPressStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}

/// One rail control. Selected shows as the white disc with a black icon; an option that is
/// switched off (subtitles) dims its icon to gray. The icon itself never changes.
private struct RailLabel: View {
    let icon: LBIcon
    let label: String
    let active: Bool
    var dimmed = false
    let presses: Int

    var body: some View {
        VStack(spacing: 4) {
            icon.image(22)
                .iconPress(icon, trigger: presses)
                .foregroundStyle(active ? LBColor.onPrimary : dimmed ? LBColor.textMuted : LBColor.text)
                .frame(width: 46, height: 46)
                .glassEffect(cornerRadius: 23, tint: active ? LBColor.primary : .black.opacity(0.25))
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(LBColor.text)
                .monospacedDigit()
                .shadow(color: .black.opacity(0.5), radius: 4)
        }
        .frame(minWidth: 52)
        .contentShape(Rectangle())
    }
}

private struct RailPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(LBMotion.press, value: configuration.isPressed)
    }
}
