import SwiftUI

/// One clip page. A portrait clip fills the screen; a landscape clip sits at 16:9 in the upper
/// middle on black, with the subtitle line centred under it. The right rail stands at the right
/// edge, and the progress line floats a little above the tab bar under the speaker's row, as wide
/// as the row, either way. A finger on the line scrubs the clip.
struct ClipPage: View {
    @Environment(\.feedBottomInset) private var bottomInset
    @Environment(\.feedTopInset) private var topInset
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let clip: Clip
    let isActive: Bool
    let onMore: (Clip) -> Void
    /// When the last tap on the clip landed, to tell a double tap from two taps.
    @State private var lastTap: Date?

    var body: some View {
        let player = model.player(for: page)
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

                // A tap pauses or plays at once. A second tap within 0.35 s makes a double tap,
                // which turns hands-free over: its two taps paused and played again, so the clip
                // keeps going.
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        player?.togglePlay()
                        let now = Date.now
                        if let lastTap, now.timeIntervalSince(lastTap) < 0.35 {
                            self.lastTap = nil
                            model.toggleHandsFree()
                        } else {
                            lastTap = now
                        }
                    }
                    .accessibilityHidden(true)

                if let player, player.userPaused, isActive, model.card == nil {
                    LBIcon.watch.image(52)
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                        .accessibilityIdentifier("clip-paused")
                }

                if model.card == nil || !isActive {
                    PlayerClock(player: isActive ? player : nil) { time in
                        SubtitleLine(model: model, page: page, clip: clip, time: time)
                    }
                        .padding(.leading, 18)
                        .padding(.trailing, Self.railWidth)
                        .frame(maxWidth: .infinity, maxHeight: .infinity,
                               alignment: clip.isLandscape ? .top : .bottom)
                        .padding(.top, clip.isLandscape ? landscapeTop + landscapeHeight + 30 : 0)
                        .padding(.bottom, clip.isLandscape ? 0 : bottomInset + Self.lineRoom + 40)
                    BottomRow(clip: clip)
                        .padding(.trailing, Self.railWidth)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, bottomInset + Self.lineRoom + 14)
                    RightRail(model: model, page: page, clip: clip, isSlow: player?.isSlow ?? false,
                              onMore: { onMore(clip) })
                        .padding(.trailing, 10)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .padding(.bottom, bottomInset + 12)
                }
                PlayerClock(player: isActive ? player : nil) { time in
                    ScrubLine(player: isActive ? player : nil, duration: clip.duration, time: time)
                }
                    .padding(.leading, 20)
                    .padding(.trailing, Self.railWidth)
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
    /// The room the progress line takes above the tab bar under the speaker's row and subtitles:
    /// its 28pt strip, less the 8pt the row already kept clear. The rail stands beside the line.
    static let lineRoom: CGFloat = 20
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

/// How far the clip has played, as a line 14pt above the tab bar, beside the right rail.
/// The 28pt strip around it takes a drag: the line thickens and the clip follows the finger, then
/// plays on when it lifts. VoiceOver moves it in tenths.
private struct ScrubLine: View {
    let player: ClipPlayer?
    let duration: Double
    let time: Double

    var body: some View {
        let scrubbing = player?.isScrubbing ?? false
        let progress = duration > 0 ? min(1, max(0, time / duration)) : 0
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.22))
                Capsule().fill(LBColor.text).frame(width: proxy.size.width * progress)
            }
            .frame(height: scrubbing ? 6 : 3)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { player?.scrub(to: $0.location.x / max(1, proxy.size.width)) }
                .onEnded { _ in player?.endScrub() })
        }
        .frame(height: 28)
        .animation(LBMotion.press, value: scrubbing)
        .sensoryFeedback(.selection, trigger: scrubbing) { _, now in now && Haptics.isEnabled }
        .accessibilityElement()
        .accessibilityLabel("Playback")
        .accessibilityValue("\(Int((progress * 100).rounded())) percent")
        .accessibilityIdentifier("clip-progress")
        .accessibilityAdjustableAction { direction in
            guard let player else { return }
            let step = direction == .increment ? 0.1 : -0.1
            player.scrub(to: progress + step)
            player.endScrub()
        }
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

/// Reads the player's time in its own body, so the 30 ticks a second it changes redraw only what
/// it wraps (the subtitle line, the progress line) and not the whole page with its video and rail.
private struct PlayerClock<Content: View>: View {
    let player: ClipPlayer?
    @ViewBuilder let content: (Double) -> Content

    var body: some View {
        content(player?.time ?? 0)
    }
}
