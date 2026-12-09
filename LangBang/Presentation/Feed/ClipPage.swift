import SwiftUI

/// One clip page. A portrait clip fills the screen; a landscape clip sits at 16:9 in the upper
/// middle on black, with the subtitle line centred under it. The right rail stands at the right
/// edge, the speaker's row sits just above the tab bar, and the progress line runs along the bar's
/// top edge, either way.
struct ClipPage: View {
    @Environment(\.feedBottomInset) private var bottomInset
    @Environment(\.feedTopInset) private var topInset
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let clip: Clip
    let isActive: Bool
    let onMore: (Clip) -> Void

    var body: some View {
        let player = model.player(for: page)
        let time = isActive ? (player?.time ?? 0) : 0
        GeometryReader { proxy in
            let landscapeHeight = proxy.size.width * 9 / 16
            // High enough that the right rail starts under the video, not over it, and low enough
            // to clear the words counter by 8pt.
            let landscapeTop = max(proxy.size.height * 0.135, topInset + LBLayout.feedTopBar + 8)
            ZStack(alignment: .top) {
                ClipBackdrop(clip: clip)
                if clip.isLandscape {
                    if let player {
                        PlayerLayerView(player: player.player, fill: false)
                            .frame(width: proxy.size.width, height: landscapeHeight)
                            .offset(y: landscapeTop)
                            .accessibilityHidden(true)
                    }
                } else {
                    if let player {
                        PlayerLayerView(player: player.player)
                            .accessibilityHidden(true)
                    }
                    ClipScrim().allowsHitTesting(false)
                }

                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { player?.togglePlay() }
                    .accessibilityHidden(true)

                if let player, player.userPaused, isActive, model.card == nil {
                    LBIcon.watch.image(52)
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }

                if model.card == nil || !isActive {
                    SubtitleLine(model: model, page: page, clip: clip, time: time)
                        .padding(.leading, 18)
                        .padding(.trailing, Self.railWidth)
                        .frame(maxWidth: .infinity, maxHeight: .infinity,
                               alignment: clip.isLandscape ? .top : .bottom)
                        .padding(.top, clip.isLandscape ? landscapeTop + landscapeHeight + 30 : 0)
                        .padding(.bottom, clip.isLandscape ? 0 : bottomInset + 40)
                    BottomRow(clip: clip)
                        .padding(.trailing, Self.railWidth)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, bottomInset + 14)
                    RightRail(model: model, page: page, clip: clip, isSlow: player?.isSlow ?? false,
                              onMore: { onMore(clip) })
                        .padding(.trailing, 10)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .padding(.bottom, bottomInset + 12)
                }
                ClipProgressLine(progress: clip.duration > 0 ? min(1, time / clip.duration) : 0)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, bottomInset)
            }
        }
        .ignoresSafeArea()
        .clipped()
        // For UI tests: which page is in front, and whether it has counted yet.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(isActive ? "active-clip" : "clip-page")
        .accessibilityLabel(page.id)
        .accessibilityValue(model.isCounted(clip) ? "counted" : "not counted")
    }

    /// The room the right rail takes at the right edge.
    static let railWidth: CGFloat = 72
}

/// Darkens the top for the bar and the lower half for the subtitles, so white text reads on any frame.
private struct ClipScrim: View {
    var body: some View {
        LinearGradient(stops: [.init(color: .black.opacity(0.5), location: 0), .init(color: .clear, location: 0.2),
                               .init(color: .clear, location: 0.42), .init(color: .black.opacity(0.82), location: 0.78)],
                       startPoint: .top, endPoint: .bottom)
    }
}

/// Shown while the player isn't ready: black and the clip's glyph.
struct ClipBackdrop: View {
    let clip: Clip

    var body: some View {
        ZStack {
            clip.isLandscape ? LBColor.ink : LBColor.inkRaised
            Text(clip.glyph)
                .font(LBFont.japanese(420, weight: .bold))
                .foregroundStyle(.white.opacity(0.06))
                .offset(x: -40, y: -60)
        }
    }
}

/// How far the clip has played, as a hairline along the bottom edge.
private struct ClipProgressLine: View {
    let progress: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.white.opacity(0.22))
                Rectangle().fill(LBColor.text).frame(width: proxy.size.width * progress)
            }
        }
        .frame(height: 3)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Who is speaking and the topic, under the subtitles.
private struct BottomRow: View {
    @Environment(AppModel.self) private var app
    let clip: Clip

    var body: some View {
        HStack(spacing: 8) {
            Text(clip.speaker)
                .lineLimit(1)
            Text(app.library.topic(clip.topic)?.name ?? "")
                .opacity(0.62)
                .lineLimit(1)
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(LBColor.text.opacity(0.85))
        .shadow(color: .black.opacity(0.6), radius: 8)
        .accessibilityElement(children: .combine)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 20)
    }
}

extension Clip {
    /// The speaker as credited, without the licence: "Ryuji (cooking YouTuber), ..." gives "Ryuji".
    var speaker: String {
        let first = voice.split(separator: ",").first.map(String.init) ?? voice
        return (first.split(separator: "(").first.map(String.init) ?? first).trimmingCharacters(in: .whitespaces)
    }

    /// PLACEHOLDER: the clip has no like count of its own, so Banger shows a stable number made from
    /// the clip id, plus one when the learner pressed it. A real count replaces this.
    func bangerCount(pressed: Bool) -> Int {
        let base = id.unicodeScalars.reduce(7) { ($0 &* 31 &+ Int($1.value)) % 2_900 } + 120
        return base + (pressed ? 1 : 0)
    }
}
