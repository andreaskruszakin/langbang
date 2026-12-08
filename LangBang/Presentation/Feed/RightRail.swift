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

    var body: some View {
        let sentenceSaved = app.isSentenceSaved(item.clip.id)
        VStack(spacing: 14) {
            Button(action: onTopic) {
                TopicAvatar(glyph: app.library.topic(item.clip.topic)?.glyph ?? "語")
            }
            .accessibilityLabel("Topic: \(app.library.topic(item.clip.topic)?.name ?? "")")
            .padding(.bottom, 4)

            RailButton(icon: "arrow.counterclockwise", label: "Replay", id: "rail-replay") {
                model.replay(item); tick += 1
            }
            RailButton(icon: "tortoise.fill", label: "0.75×", id: "rail-slow", active: isSlow) {
                model.slow(item); tick += 1
            }
            RailButton(icon: model.subtitleMode == .off ? "captions.bubble" : "captions.bubble.fill",
                       label: model.subtitleMode.railLabel, id: "rail-subs") {
                withAnimation(LBMotion.press) { model.cycleSubtitles() }
                tick += 1
            }
            RailButton(icon: sentenceSaved ? "bookmark.fill" : "bookmark",
                       label: sentenceSaved ? "Saved" : "Line", id: "rail-save-line", active: sentenceSaved) {
                model.toggleSentence(item); tick += 1
            }
            ShareLink(item: model.shareText(item.clip)) {
                RailLabel(icon: "arrowshape.turn.up.right.fill", label: "Share", active: false)
            }
            .simultaneousGesture(TapGesture().onEnded { model.logShare(item) })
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
    let icon: String
    let label: String
    let id: String
    var active = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            RailLabel(icon: icon, label: label, active: active)
        }
        .buttonStyle(RailPressStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}

private struct RailLabel: View {
    let icon: String
    let label: String
    let active: Bool

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(active ? LBColor.onPrimary : LBColor.text)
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
