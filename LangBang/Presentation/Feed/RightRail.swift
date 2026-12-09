import SwiftUI

/// The right-edge stack at thumb height, back from before the study flow because Andreas missed
/// it: Banger with its count, replay, slower, subtitles, share, and More for hands-free and report.
struct RightRail: View {
    @Environment(AppModel.self) private var app
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let clip: Clip
    let isSlow: Bool
    let onMore: () -> Void
    @State private var tick = 0
    @State private var shares = 0
    @State private var bangs = 0

    var body: some View {
        let hot = app.isBanger(clip.id)
        // Tighter under a landscape clip, whose video now starts below the words counter, so the
        // stack still starts under the video.
        VStack(spacing: clip.isLandscape ? 4 : 10) {
            Button {
                bangs += 1
                if !hot { Haptics.tap() }
                withAnimation(LBMotion.press) { app.toggleBanger(clip.id) }
            } label: {
                RailLabel(icon: .banger, label: clip.bangerCount(pressed: hot).formatted(.number.notation(.compactName)),
                          tint: hot ? LBColor.accent : nil, presses: bangs)
            }
            .buttonStyle(RailPressStyle())
            .accessibilityLabel(hot ? "Banger, pressed" : "Banger")
            .accessibilityIdentifier("banger")

            RailButton(icon: .replay, label: "Replay", id: "rail-replay") {
                model.replay(page); tick += 1
            }
            RailButton(icon: .slow, label: "0.75×", id: "rail-slow", active: isSlow,
                       spoken: isSlow ? "Slower, on" : "Slower") {
                model.slow(page); tick += 1
            }
            RailButton(icon: .subtitles, label: model.subtitleMode.short, id: "rail-subtitles",
                       dimmed: model.subtitleMode == .off) {
                withAnimation(LBMotion.press) { model.cycleSubtitles() }
                tick += 1
            }
            ShareLink(item: model.shareText(clip)) {
                RailLabel(icon: .share, label: "Share", presses: shares)
            }
            .simultaneousGesture(TapGesture().onEnded { model.logShare(clip); shares += 1 })
            .accessibilityIdentifier("rail-share")
            RailButton(icon: .more, label: "More", id: "more", action: onMore)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: tick) { _, _ in Haptics.isEnabled }
    }
}

private struct RailButton: View {
    let icon: LBIcon
    let label: String
    let id: String
    var active = false
    var dimmed = false
    /// What VoiceOver says, when the label on screen is a value such as "0.75×".
    var spoken: String?
    let action: () -> Void
    @State private var presses = 0

    var body: some View {
        Button {
            presses += 1
            action()
        } label: {
            RailLabel(icon: icon, label: label, tint: active ? LBColor.primary : nil, dimmed: dimmed, presses: presses)
        }
        .buttonStyle(RailPressStyle())
        .accessibilityLabel(spoken ?? label)
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

/// One rail control: the icon on a glass disc and a short label under it. A control that is on
/// takes a filled disc (white, or red for Banger); one switched off (subtitles) dims its icon. The
/// icon itself never changes.
private struct RailLabel: View {
    let icon: LBIcon
    let label: String
    var tint: Color?
    var dimmed = false
    let presses: Int

    var body: some View {
        VStack(spacing: 4) {
            icon.image(22)
                .iconPress(icon, trigger: presses)
                .foregroundStyle(tint == LBColor.primary ? LBColor.onPrimary : dimmed ? LBColor.textMuted : LBColor.text)
                .frame(width: 46, height: 46)
                .glassEffect(cornerRadius: 23, tint: tint ?? .black.opacity(0.25))
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(LBColor.text)
                .monospacedDigit()
                .contentTransition(.numericText())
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
