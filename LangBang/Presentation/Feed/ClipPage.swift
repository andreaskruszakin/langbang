import SwiftUI

/// One page of the feed: the clip, its timed subtitles and the right rail.
struct ClipPage: View {
    let model: FeedViewModel
    let item: FeedViewModel.Item
    let isActive: Bool
    let onTopic: () -> Void

    var body: some View {
        let player = model.player(for: item)
        ZStack(alignment: .bottom) {
            ClipBackdrop(clip: item.clip)
            if let player {
                PlayerLayerView(player: player.player)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
            }
            LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .center, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { player?.togglePlay() }
                .accessibilityHidden(true)

            if let player, player.userPaused || player.isWaiting, isActive, model.card == nil {
                Image(systemName: player.isWaiting ? "arrow.counterclockwise" : "play.fill")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(maxHeight: .infinity)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }

            VStack(spacing: 0) {
                if !model.returningWords(in: item.clip).isEmpty {
                    ReturnBadge()
                        .padding(.top, 116)
                }
                Spacer(minLength: 0)
                HStack(alignment: .bottom, spacing: 8) {
                    SubtitleBlock(model: model, item: item, time: isActive ? (player?.time ?? 0) : 0)
                        .frame(maxWidth: .infinity)
                    RightRail(model: model, item: item, isSlow: player?.isSlow ?? false, onTopic: onTopic)
                }
                .padding(.leading, DSSpacing.screenPadding)
                .padding(.trailing, 10)
                .padding(.bottom, 112)
            }
        }
        .clipped()
    }
}

/// Shown while the player isn't ready: the topic's dark tone and the clip's glyph.
private struct ClipBackdrop: View {
    let clip: Clip

    var body: some View {
        ZStack {
            LBColor.inkRaised
            Text(clip.glyph)
                .font(LBFont.japanese(420, weight: .bold))
                .foregroundStyle(.white.opacity(0.06))
                .offset(x: -40, y: -60)
        }
        .ignoresSafeArea()
    }
}

/// A saved word is back in this clip. Its token carries the ring.
private struct ReturnBadge: View {
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.uturn.backward.circle.fill")
                .font(.system(size: 14, weight: .semibold))
            Text("That word again")
                .font(.system(size: 14, weight: .semibold))
        }
        .foregroundStyle(LBColor.text)
        .padding(.horizontal, 14)
        .frame(height: 34)
        .glassEffect(cornerRadius: 17, tint: LBColor.accent.opacity(0.35))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("seen-before")
    }
}
