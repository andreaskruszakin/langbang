import SwiftUI

/// One clip, as the card in front of the deck. A portrait clip fills the card; a landscape clip sits
/// at 16:9 near the card's top on black, with the subtitles under it so they never cover the picture.
/// The progress line runs along the card's bottom edge, and a finger on it scrubs the clip.
///
/// A double tap wins over the single tap so it never changes playback. With
/// Banger on a double tap (`LBFeed.bangerPlacement`) it also makes the clip a Banger, the star
/// catching the light under the finger.
struct ClipPage: View {
    @Environment(AppModel.self) private var app
    @Environment(\.cardsStill) private var reduceMotion
    let model: FeedViewModel
    let page: FeedViewModel.Page
    let clip: Clip
    let isActive: Bool
    /// How much of the next speaker is still under the front card.
    var cover: CGFloat = 0
    var returning = false
    /// The new word started being said, at this frame in `DotFlights.space`.
    var onSaid: ((CGRect) -> Void)?
    @State private var tapPoint: CGPoint?
    @State private var pop: BangPop?
    @State private var showingWord = false
    @Environment(\.cutProgress) private var cut
    private var preview: DictionarySelection? { isActive ? model.preview : nil }

    var body: some View {
        let player = model.player(for: page)
        let still = returning
            ? app.library.videoURL(for: clip).flatMap { FrameCache.shared.preview(url: $0) }
            : player?.stillForCut(cut > 0.001)
        GeometryReader { proxy in
            // A wide clip shares the available height with its translation. On short screens or
            // long lines the movie scales down, keeping all the words above the scrubber.
            let reading = showingWord
            let layout = clip.isLandscape
                ? AnyLayout(VStackLayout(spacing: 16))
                : AnyLayout(ZStackLayout(alignment: .bottom))
            ZStack {
                layout {
                    movie(player, still: still)
                        .frame(maxHeight: clip.isLandscape ? proxy.size.width * 9 / 16 : .infinity)
                        .anchorPreference(key: MovieBounds.self, value: .bounds) { $0 }
                    // The hidden line still reserves its space and anchors the return flight.
                    if !isActive || model.card == nil {
                        PlayerClock(player: isActive ? player : nil) { time in
                            SubtitleLine(model: model, page: page, clip: clip, time: time, onSaid: isActive ? onSaid : nil)
                        }
                        .padding(.horizontal, 12)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, clip.isLandscape ? 0 : 30)
                        .opacity(reading ? 0 : max(0, 1 - cover * 3))
                        .accessibilityElement(children: reading ? .ignore : .contain)
                        .accessibilityHidden(reading)
                    }
                }
                .padding(.top, clip.isLandscape ? 12 : 0)
                .padding(.bottom, clip.isLandscape ? 32 : 0)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .coordinateSpace(name: "clip")
                if (isActive || returning) && !reading {
                    PlayerClock(player: player) { time in
                        ScrubLine(player: player, duration: clip.duration, time: time)
                    }
                    .padding(.horizontal, 18)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                }

                if let pop {
                    BangPopView(still: reduceMotion) {
                        if self.pop?.id == pop.id { self.pop = nil }
                    }
                        .id(pop.id)
                        .position(pop.at)
                }
            }
            .onChange(of: app.isBanger(clip.id)) { _, liked in
                guard isActive else { return }
                // A button like lands above the controls, clear of the subtitles.
                let point = tapPoint ?? CGPoint(x: proxy.size.width * 0.5, y: proxy.size.height * 0.42)
                pop = liked ? BangPop(at: point) : nil
                tapPoint = nil
            }
        }
        // The paused frame, captions and controls share one Metal pass. Keep the live
        // AVPlayerLayer mounted outside it so a cancelled drag restores video immediately.
        .background(still == nil ? Color.clear : LBColor.ink)
        // Soften thin strokes before the shader samples them at wider intervals.
        .blur(radius: still == nil ? 0 : cut * 3)
        .glassSmear(progress: still == nil ? 0 : cut, style: .swipe)
        .backgroundPreferenceValue(MovieBounds.self) { anchor in
            GeometryReader { proxy in
                if let anchor {
                    let rect = proxy[anchor]
                    // Expose the speaker's upper third in the sliver at rest. Only translate
                    // the layer: its crop and size already match the playing movie.
                    let lift = proxy.size.height - rect.minY - rect.height * 0.29
                    ZStack {
                        ClipBackdrop(clip: clip)
                        if let url = app.library.videoURL(for: clip), let poster = FrameCache.shared.preview(url: url) {
                            Image(uiImage: poster)
                                .resizable()
                                .aspectRatio(contentMode: clip.isLandscape ? .fit : .fill)
                                .frame(width: rect.width, height: rect.height)
                        }
                        if let player {
                            PlayerLayerView(player: player.player, fill: !clip.isLandscape, pageID: page.id)
                        }
                    }
                    .frame(width: rect.width, height: rect.height)
                    .clipped()
                    .position(x: rect.midX, y: rect.midY + lift * cover)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .background(LBColor.ink)
        .allowsHitTesting(isActive && preview == nil)
        .accessibilityHidden(!isActive || preview != nil)
        .overlayPreferenceValue(SubtitleBounds.self) { bounds in
            GeometryReader { proxy in
                if let selection = preview {
                    Button(action: closeWord) {
                        Color.black.opacity(showingWord ? 0.08 : 0).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back to clip")
                    WordPanel(model: model, page: page, selection: selection,
                              origin: bounds[selection.tokenIndex].map { proxy[$0] },
                              visible: showingWord, close: closeWord)
                        .allowsHitTesting(showingWord)
                        .transition(.identity)
                }
            }
            .onChange(of: preview != nil, initial: true) { _, present in
                withAnimation(reduceMotion ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: 0.28)) {
                    showingWord = present
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: LBFeed.corner, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: LBFeed.corner, style: .continuous)
                .strokeBorder(.white.opacity(0.12), lineWidth: 0.5)
                .allowsHitTesting(false)
        }
        // For UI tests: which page is in front, and whether it has counted yet.
        .accessibilityElement(children: isActive ? .contain : .ignore)
        .accessibilityIdentifier(isActive ? "active-clip" : "clip-page")
        .accessibilityLabel(page.id)
        .accessibilityValue(model.isCounted(clip) ? "counted" : "not counted")
    }

    // Hold the speaker and subtitle anchors until the paper is back on the chip.
    private func closeWord() {
        guard showingWord, let preview else { return }
        withAnimation(reduceMotion ? nil : .timingCurve(0.32, 0, 0.2, 1, duration: 0.26)) {
            showingWord = false
        } completion: {
            if !showingWord, model.preview == preview { model.closePreview() }
        }
    }

    private func movie(_ player: ClipPlayer?, still: UIImage?) -> some View {
        ZStack {
            Color.clear
            if let player {
                if let still {
                    GeometryReader { proxy in
                        Image(uiImage: still)
                            .resizable()
                            .aspectRatio(contentMode: clip.isLandscape ? .fit : .fill)
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .clipped()
                            .onAppear { CardHapticTrace.shared.mark(returning ? "reverseFrost" : "frost") }
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
                if !clip.isLandscape {
                    ClipScrim().opacity(showingWord ? 0.25 : 1).allowsHitTesting(false)
                }
                if isActive && preview == nil {
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(SpatialTapGesture(count: 2, coordinateSpace: .named("clip"))
                            .exclusively(before: SpatialTapGesture())
                            .onEnded { tap in
                                switch tap {
                                case .first(let value): doubleTapped(at: value.location)
                                case .second: player.togglePlay()
                                }
                            })
                        .accessibilityHidden(true)
                }
                if player.userPaused, isActive, model.card == nil, model.preview == nil {
                    LBIcon.watch.image(52)
                        .foregroundStyle(.white.opacity(0.85))
                        .allowsHitTesting(false)
                        .transition(.opacity)
                        .accessibilityElement()
                        .accessibilityLabel("Paused")
                        .accessibilityIdentifier("clip-paused")
                }
            }
        }
        .clipped()
    }

    private func doubleTapped(at location: CGPoint) {
        guard LBFeed.bangerPlacement == .doubleTap, !app.isBanger(clip.id) else { return }
        tapPoint = location
        model.bang(clip)
    }
}

/// Wide clips share height with their captions. Use the actual movie rectangle for both layers.
private struct MovieBounds: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

/// Darkens the lower part of a portrait clip, so white subtitles read on any frame.
private struct ClipScrim: View {
    var body: some View {
        LinearGradient(stops: [.init(color: .clear, location: 0.42), .init(color: .black.opacity(0.7), location: 0.85)],
                       startPoint: .top, endPoint: .bottom)
    }
}

/// One reaction per new like, whether it came from the button or the picture.
private struct BangPop: Identifiable {
    let id = UUID()
    let at: CGPoint
}

/// The glass catches the light as the mark lands, then clears as it fades.
private struct BangPopView: View {
    let still: Bool
    let onDone: () -> Void
    @State private var phase = 0

    var body: some View {
        LBIcon.banger.image(62)
            .foregroundStyle(.white)
            .padding(7)
            .keyframeAnimator(initialValue: CGFloat.zero, trigger: phase > 0) { mark, progress in
                mark.refractedMark(phase: still ? 0.52 : progress)
            } keyframes: { _ in
                LinearKeyframe(1, duration: still ? 0 : 0.64)
            }
            .scaleEffect(still ? 1 : [0.4, 1.15, 1, 0.9][phase])
            .rotationEffect(.degrees(still ? 0 : [-14, 6, 0, 0][phase]))
            .opacity([0, 1, 1, 0][phase])
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task {
                CardHapticTrace.shared.mark("likePop")
                withAnimation(still ? LBMotion.press : .spring(duration: 0.32, bounce: 0.5)) { phase = 1 }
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

/// Reads the player's time in its own body, so the 30 ticks a second it changes redraw only what
/// it wraps (the subtitle line, the progress line) and not the whole page with its video and controls.
struct PlayerClock<Content: View>: View {
    let player: ClipPlayer?
    @ViewBuilder let content: (Double) -> Content

    var body: some View {
        content(player?.time ?? 0)
    }
}
