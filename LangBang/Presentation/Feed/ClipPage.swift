import SwiftUI

/// One clip, as the card in front of the deck. A portrait clip fills the card; a landscape clip sits
/// at 16:9 near the card's top on black, with the subtitles under it so they never cover the picture.
/// The progress line runs along the card's bottom edge, and a finger on it scrubs the clip.
///
/// One tap pauses or plays at once. A double tap is two of those, so the clip keeps going, and with
/// Banger on a double tap (`LBFeed.bangerPlacement`) it also makes the clip a Banger, the Bang mark
/// popping white under the finger.
struct ClipPage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let clip: Clip
    let isActive: Bool
    /// The new word started being said, at this frame in `DotFlights.space`.
    var onSaid: ((CGRect) -> Void)?
    /// Bang marks popping where a double tap landed.
    @State private var pops: [BangPop] = []
    @Environment(\.cutProgress) private var cut

    var body: some View {
        let player = model.player(for: page)
        GeometryReader { proxy in
            let landscapeHeight = proxy.size.width * 9 / 16
            let landscapeTop = proxy.size.height * 0.12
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
                // The cut: the clip's frame, frozen, seen through the reeded glass.
                if let still = player?.stillForCut(cut > 0.001) {
                    Image(uiImage: still)
                        .resizable()
                        .aspectRatio(contentMode: clip.isLandscape ? .fit : .fill)
                        .frame(width: proxy.size.width, height: clip.isLandscape ? landscapeHeight : proxy.size.height)
                        .clipped()
                        .glassSmear(progress: cut)
                        .offset(y: clip.isLandscape ? landscapeTop : 0)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }

                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { player?.togglePlay() }
                    .simultaneousGesture(SpatialTapGesture(count: 2).onEnded { doubleTapped(at: $0.location) })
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
                        SubtitleLine(model: model, page: page, clip: clip, time: time, onSaid: onSaid)
                    }
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity, maxHeight: .infinity,
                               alignment: clip.isLandscape ? .top : .bottom)
                        .padding(.top, clip.isLandscape ? landscapeTop + landscapeHeight + 24 : 0)
                        .padding(.bottom, clip.isLandscape ? 0 : 30)
                }
                PlayerClock(player: isActive ? player : nil) { time in
                    ScrubLine(player: isActive ? player : nil, duration: clip.duration, time: time)
                }
                    .padding(.horizontal, 18)
                    .frame(maxHeight: .infinity, alignment: .bottom)

                ForEach(pops) { pop in
                    BangPopView(still: reduceMotion) { pops.removeAll { $0.id == pop.id } }
                        .position(pop.at)
                }
            }
        }
        .background(LBColor.ink)
        .clipShape(RoundedRectangle(cornerRadius: LBFeed.corner, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: LBFeed.corner, style: .continuous)
                .strokeBorder(.white.opacity(0.12), lineWidth: 0.5)
                .allowsHitTesting(false)
        }
        // For UI tests: which page is in front, and whether it has counted yet.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(isActive ? "active-clip" : "clip-page")
        .accessibilityLabel(page.id)
        .accessibilityValue(model.isCounted(clip) ? "counted" : "not counted")
    }

    private func doubleTapped(at location: CGPoint) {
        guard LBFeed.bangerPlacement == .doubleTap else { return }
        pops.append(BangPop(at: location))
        model.bang(clip)
    }
}

/// Darkens the lower part of a portrait clip, so white subtitles read on any frame.
private struct ClipScrim: View {
    var body: some View {
        LinearGradient(stops: [.init(color: .clear, location: 0.42), .init(color: .black.opacity(0.7), location: 0.85)],
                       startPoint: .top, endPoint: .bottom)
    }
}

/// One Bang mark popping where a double tap landed.
private struct BangPop: Identifiable {
    let id = UUID()
    let at: CGPoint
}

/// The Bang mark, white with a faint red and blue split, popping up under the finger and fading.
private struct BangPopView: View {
    let still: Bool
    let onDone: () -> Void
    @State private var phase = 0

    var body: some View {
        BangMark(height: 96, color: .white)
            .spillSplit(2)
            .shadow(color: .black.opacity(0.45), radius: 9, y: 8)
            .scaleEffect(still ? 1 : [0.4, 1.15, 1, 0.9][phase])
            .rotationEffect(.degrees(still ? 0 : [-14, 6, 0, 0][phase]))
            .opacity([0, 1, 1, 0][phase])
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task {
                withAnimation(.spring(duration: 0.32, bounce: 0.5)) { phase = 1 }
                try? await Task.sleep(for: .milliseconds(240))
                withAnimation(.easeOut(duration: 0.2)) { phase = 2 }
                try? await Task.sleep(for: .milliseconds(420))
                withAnimation(.easeIn(duration: 0.2)) { phase = 3 }
                try? await Task.sleep(for: .milliseconds(220))
                onDone()
            }
    }
}

/// Shown while the player isn't ready: black and the clip's glyph.
struct ClipBackdrop: View {
    let clip: Clip

    var body: some View {
        // The glyph is an overlay, so its 420pt never makes the card wider than the card.
        (clip.isLandscape ? LBColor.ink : LBColor.inkRaised)
            .overlay {
                Text(clip.glyph)
                    .font(LBFont.japanese(420, weight: .bold))
                    .foregroundStyle(.white.opacity(0.06))
                    .fixedSize()
                    .offset(x: -40, y: -60)
            }
            .clipped()
    }
}

/// How far the clip has played, as a line along the bottom of the clip's card.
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
                Capsule().fill(Color.white.opacity(0.18))
                Capsule().fill(LBColor.text).frame(width: proxy.size.width * progress)
            }
            .frame(height: scrubbing ? 6 : 2)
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
