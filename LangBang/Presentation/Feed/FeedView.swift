import SwiftUI

/// The feed as a deck of cards (feed-v2, B v5). The clip in front is a card inset from the screen's
/// sides, with up to two cards behind it; swipe it up and it flies off the top and the next one comes
/// forward. Under the deck is your word's card in hand, filling a pip each time the word is heard, the
/// clip tools and Banger. Cards, checks and the round end hold the deck still until they are done,
/// and hide the tab bar. Everything is dark.
struct FeedView: View {
    @Environment(AppModel.self) private var app
    @Bindable var model: FeedViewModel
    let onWords: () -> Void
    @State private var showTopics = false
    @State private var showProgress = false
    @State private var more: Clip?
    @State private var openedMore = false
    @State private var showTools = false
    @State private var showRound = false
    @State private var flights = DotFlights()
    @Environment(\.cardsStill) private var still

    var body: some View {
        // The tab bar's top edge, read before the pages ignore the safe area.
        GeometryReader { proxy in
            feed.environment(\.feedBottomInset, proxy.safeAreaInsets.bottom)
                .environment(\.feedTopInset, proxy.safeAreaInsets.top)
        }
        .environment(\.cardFace, LBFeed.cardFace)
        .animation(LBMotion.arrive, value: model.hidesTabBar)
    }

    private var feed: some View {
        ZStack(alignment: .top) {
            LBColor.ink.ignoresSafeArea()
            if let page = model.activePage, page.clip == nil {
                fullPage(page)
            }
            Deck(model: model, flights: flights)
                .padding(.top, LBFeed.deckTop)
                .padding(.bottom, LBFeed.deckBottom)
                .padding(.horizontal, LBFeed.inset)

            if model.card == nil, let clip = model.activePage?.clip {
                HandRow(model: model, flights: flights, clip: clip, showTools: $showTools, showRound: $showRound)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .transition(.opacity)
            }

            if let word = model.card, let clip = model.activePage?.clip {
                NewWordCard(model: model, wordID: word, clip: clip)
                    .id(word)
            }

            FeedTopBar(onProgress: { showProgress = true }, onWords: onWords)
                .background {
                    if !model.hidesTabBar {
                        LBColor.ink.opacity(0.78).ignoresSafeArea(edges: .top)
                    }
                }
            NoticeView(model: model)
            CelebrationStamp()
            if showTools, let clip = model.activePage?.clip, model.card == nil {
                ToolsMenu(model: model, clip: clip, onTopics: { showTools = false; showTopics = true },
                          onMore: { showTools = false; more = clip }, onClose: { showTools = false })
            }
            DotFlightLayer(flights: flights)
        }
        .coordinateSpace(name: DotFlights.space)
        .animation(LBMotion.press, value: model.card == nil)
        .onChange(of: model.activeID) { old, new in
            showTools = false
            model.activeChanged(from: old, to: new)
        }
        .onChange(of: model.round?.number) { _, _ in flights.reset() }
        .onChange(of: model.exampleCount) { previous, count in
            guard count > previous, let clip = model.round?.counted.last else { return }
            flights.launch(clipID: clip.id, index: count - 1, still: still)
        }
        // Topics change here or in Settings; either way the feed starts over.
        .onChange(of: app.topics) { _, topics in if !topics.isEmpty { model.restart() } }
        .sheet(item: $model.dictionary) { selection in
            DictionarySheet(selection: selection)
        }
        .task(id: model.activePage?.id) {
            guard app.options.openMore, !openedMore, let clip = model.activePage?.clip else { return }
            openedMore = true
            more = clip
        }
        .sheet(item: $more) { clip in
            MoreSheet(model: model, clip: clip)
        }
        .sheet(isPresented: $showTopics) {
            TopicPickerView { topics in
                app.setTopics(topics)
                showTopics = false
            }
            .presentationBackground(LBColor.ink)
        }
        .sheet(isPresented: $showProgress) { ProgressSheet() }
        .sheet(isPresented: $showRound) { RoundSummary(model: model) }
        .onChange(of: showTopics || showProgress || showRound || more != nil) { _, covered in
            model.isVisible = !covered && app.tab == .watch
        }
        .task {
            // A sheet asked for while the feed is still appearing is dropped, so wait a beat.
            try? await Task.sleep(for: .milliseconds(400))
            if app.options.openProgress { showProgress = true }
        }
    }

    /// The checks and the round end take the whole screen, under the top bar.
    @ViewBuilder private func fullPage(_ page: FeedViewModel.Page) -> some View {
        switch page.kind {
        case .tests: TestPage(model: model, page: page, isActive: true).id(page.id)
        case .roundEnd: RoundEndPage(model: model).id(page.id)
        case .clip: EmptyView()
        }
    }
}

extension EnvironmentValues {
    /// How far above the screen's bottom edge the feed's safe area ends: the tab bar's height while it
    /// shows, the home indicator's when it hides.
    @Entry var feedBottomInset: CGFloat = 34
    /// The status bar's height over the feed, under which the top bar starts.
    @Entry var feedTopInset: CGFloat = 59
}

/// The clip in front and the cards behind it. Swipe the front card up past `LBFeed.throwDistance` and
/// it flies off the top and the next clip comes forward from behind; short of it, it springs back.
/// Pulled down, it brings back the clip before. Hands-free moving on throws the card the same way.
private struct Deck: View {
    @Environment(\.cardsStill) private var reduceMotion
    let model: FeedViewModel
    let flights: DotFlights
    @State private var drag: CGSize = .zero
    @State private var dragStart: ContinuousClock.Instant?

    var body: some View {
        let behind = min(LBFeed.behindCount, model.activePage?.clip == nil ? 0 : model.clipsLeft)
        ZStack {
            ForEach((1...LBFeed.behindCount).reversed(), id: \.self) { depth in
                BehindCard(depth: depth)
                    .opacity(depth <= behind ? 1 : 0)
            }
            if let page = model.activePage, let clip = page.clip {
                ClipPage(model: model, page: page, clip: clip, isActive: true) { frame in
                    flights.origins[clip.id] = frame
                }
                .modifier(DragFrost(amount: reduceMotion ? 0 : min(1, max(0, -drag.height / LBFeed.throwDistance))))
                .offset(x: drag.width * 0.4, y: drag.height)
                .rotationEffect(.degrees(Double(drag.width) * 0.05))
                .gesture(throwing, including: model.locksScroll ? .subviews : .all)
                .id(page.id)
                .transition(reduceMotion ? .opacity : .cutSmear)
                .zIndex(1)
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .timingCurve(0.22, 1, 0.36, 1, duration: 0.36), value: model.activeID)
        .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.32), value: behind)
    }

    private var throwing: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .onChanged { value in
                guard !model.locksScroll else { return }
                if dragStart == nil { dragStart = .now }
                drag = value.translation
            }
            .onEnded { value in
                // A held card can retain the velocity of the last move. Only a quick
                // flick can throw it before the finger crosses the distance threshold.
                let quick = dragStart.map { $0.duration(to: .now) < .milliseconds(250) } ?? false
                dragStart = nil
                let flick = quick && value.velocity.height < -450
                if value.translation.height < -LBFeed.throwDistance || flick {
                    drag = .zero
                    model.advance()
                } else {
                    if value.translation.height > LBFeed.throwDistance { model.retreat() }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) { drag = .zero }
                }
            }
    }
}

/// During a drag the finger drives the glass. On release the outgoing transition
/// takes over, without resetting the strength on the frame where the two meet.
private struct DragFrost: AnimatableModifier {
    @Environment(\.cutProgress) private var cut
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func body(content: Content) -> some View {
        content.environment(\.cutProgress, max(cut, Double(amount) * 0.88))
    }
}

/// A card stacked behind the clip: lower, smaller and fainter the deeper it sits.
private struct BehindCard: View {
    let depth: Int

    var body: some View {
        GeometryReader { proxy in
            let scale = 1 - LBFeed.behindShrink * CGFloat(depth)
            RoundedRectangle(cornerRadius: LBFeed.corner, style: .continuous)
                .fill(LBColor.deckBehind)
                .overlay {
                    RoundedRectangle(cornerRadius: LBFeed.corner, style: .continuous)
                        .strokeBorder(.white.opacity(0.1), lineWidth: 0.5)
                }
                .scaleEffect(scale)
                // Scaled about its centre, so drop it by the height it lost as well as the step.
                .offset(y: LBFeed.behindDrop * CGFloat(depth) + proxy.size.height * (1 - scale) / 2)
                .opacity(1 - 0.35 * Double(depth))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The cut between two clips. `progress` runs 1 to 0 as the next card arrives and 0 to 1 as the front
/// one leaves. It moves the card off the top or up from behind and hands `progress` down as
/// `cutProgress`, where `ClipPage` lays the glass smear (`Spill.metal`) over a still of the clip.
struct CutSmear: ViewModifier, Animatable {
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    /// The card is leaving (thrown off the top) rather than arriving from behind.
    let leaving: Bool

    func body(content: Content) -> some View {
        content
            .environment(\.cutProgress, leaving ? min(1, progress * 3.5) : 0)
            .scaleEffect(leaving ? 1 : 1 - LBFeed.behindShrink * progress)
            .offset(y: leaving ? -900 * progress : LBFeed.behindDrop * progress)
            .rotationEffect(.degrees(leaving ? -8 * progress : 0))
            .opacity(leaving ? min(1, (1 - progress) * 1.9) : 1 - progress)
            .zIndex(leaving && progress > 0 ? 2 : 1)
    }
}

extension EnvironmentValues {
    /// How far into a cut the clip card is, 0 when it isn't in one. Set by `CutSmear`.
    @Entry var cutProgress: Double = 0
}

extension AnyTransition {
    /// A clip card coming forward from behind the deck, or thrown off its top.
    static var cutSmear: AnyTransition {
        .asymmetric(insertion: .modifier(active: CutSmear(progress: 1, leaving: false), identity: CutSmear(progress: 0, leaving: false)),
                    removal: .modifier(active: CutSmear(progress: 1, leaving: true), identity: CutSmear(progress: 0, leaving: true))
                        .animation(.timingCurve(0.28, 0.08, 0.5, 1, duration: 0.36)))
    }
}

/// Keep the remaining clip count beside the word, clear of both the subtitles and the scrubber.
private struct HandRow: View {
    @Environment(AppModel.self) private var app
    let model: FeedViewModel
    let flights: DotFlights
    let clip: Clip
    @Binding var showTools: Bool
    @Binding var showRound: Bool
    @State private var bangs = 0

    private var remaining: String {
        switch model.clipsLeft {
        case 0: "Last clip"
        case 1: "1 clip left"
        default: "\(model.clipsLeft) clips left"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            HandCard(content: model.handWord.flatMap { app.card(for: $0) }, remaining: remaining,
                     count: model.exampleCount, flights: flights) {
                Haptics.tap()
                showRound = true
            }
            Button { showTools.toggle() } label: {
                LBIcon.more.image(20)
                    .frame(width: LBFeed.tools, height: LBFeed.tools)
                    .studyControl(Circle(), selected: showTools)
            }
            .buttonStyle(PressStyle(scale: 0.94))
            .accessibilityLabel("Clip tools")
            .accessibilityIdentifier("clip-tools")
            banger
        }
        .frame(maxWidth: LBFeed.controlsWidth)
        .padding(.horizontal, LBFeed.controlInset)
        .padding(.bottom, LBFeed.handGap)
    }

    @ViewBuilder private var banger: some View {
        let hot = app.isBanger(clip.id)
        let placement = LBFeed.bangerPlacement
        Button {
            bangs += 1
            if !hot { Haptics.tap() }
            withAnimation(LBMotion.press) { app.toggleBanger(clip.id) }
        } label: {
            let side = placement == .button ? LBFeed.banger : LBFeed.bangerIcon
            LBIcon.banger.image(placement == .button ? 30 : 26)
                .iconPress(.banger, trigger: bangs)
                .frame(width: side, height: side)
                .studyControl(Circle(), selected: hot)
        }
        .buttonStyle(PressStyle(scale: 0.92))
        .accessibilityLabel(hot ? "Banger, pressed" : "Banger")
        .accessibilityIdentifier("banger")
    }
}

/// Ten pips for distinct examples. A tap shows the exact count, including any beyond ten.
private struct HandCard: View {
    @Environment(\.cardsStill) private var still
    let content: CardContent?
    let remaining: String
    let count: Int
    let flights: DotFlights
    let onTap: () -> Void
    private var lit: Int { count - flights.flights.count }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(content?.written ?? "Review")
                        .font(LBFont.japanese(18, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(remaining)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(LBColor.textMuted)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(8), spacing: 4), count: 5), spacing: 4) {
                    ForEach(0..<LBFeed.pips, id: \.self) { index in
                        Circle()
                            .fill(index < lit ? LBColor.primary : .white.opacity(0.18))
                            .frame(width: 8, height: 8)
                            .scaleEffect(index == lit - 1 ? 1.15 : 1)
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(DotFlights.space)) } action: {
                                flights.pips[index] = $0
                            }
                    }
                }
                .frame(width: 56)
                .opacity(content == nil ? 0 : 1)
                .animation(still ? nil : .easeOut(duration: 0.2), value: lit)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(LBColor.textMuted)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(height: LBFeed.handHeight)
            .background(LBColor.handCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
            }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(content?.written ?? "Review"). \(remaining)")
        .accessibilityValue(count == 1 ? "1 clip with this word" : "\(count) clips with this word")
        .accessibilityHint("Shows this round")
        .accessibilityIdentifier("hand-card")
    }
}

/// The tools under the dots: replay, slower, subtitles, share, topics and More (hands-free and
/// report). It grows out of the tools button; a tap anywhere else closes it. Replay, Slower and
/// Subtitles keep it open, so a second press on Slower turns it off.
private struct ToolsMenu: View {
    @Environment(\.feedBottomInset) private var bottomInset
    let model: FeedViewModel
    let clip: Clip
    let onTopics: () -> Void
    let onMore: () -> Void
    let onClose: () -> Void
    @State private var shown = false

    var body: some View {
        let player = model.activePage.flatMap(model.player(for:))
        ZStack(alignment: .bottomTrailing) {
            Color.black.opacity(0.001)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                row(.replay, "Replay", id: "rail-replay") { if let page = model.activePage { model.replay(page) } }
                row(.slow, "Slower, 0.75×", id: "rail-slow", on: player?.isSlow ?? false) {
                    if let page = model.activePage { model.slow(page) }
                }
                row(.subtitles, "Subtitles: \(model.subtitleMode.short)", id: "rail-subtitles") {
                    withAnimation(LBMotion.press) { model.cycleSubtitles() }
                }
                ShareLink(item: model.shareText(clip)) { label(.share, "Share", on: false) }
                    .simultaneousGesture(TapGesture().onEnded { model.logShare(clip) })
                    .accessibilityIdentifier("rail-share")
                row(.level, "Topics", id: "tools-topics", action: onTopics)
                row(.more, "More", id: "more", action: onMore)
            }
            .padding(6)
            .background(Color(white: 0.118), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 0.5) }
            .shadow(color: .black.opacity(0.6), radius: 16, y: 12)
            .scaleEffect(shown ? 1 : 0.96, anchor: .bottomTrailing)
            .offset(y: shown ? 0 : 4)
            .opacity(shown ? 1 : 0)
            .padding(.trailing, LBFeed.controlInset)
            .padding(.bottom, LBFeed.handGap + LBFeed.handHeight + 10)
        }
        .onAppear { withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.22)) { shown = true } }
    }

    private func row(_ icon: LBIcon, _ title: String, id: String, on: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) { label(icon, title, on: on) }
            .buttonStyle(PressStyle())
            .accessibilityLabel(title)
            .accessibilityAddTraits(on ? .isSelected : [])
            .accessibilityIdentifier(id)
    }

    private func label(_ icon: LBIcon, _ title: String, on: Bool) -> some View {
        HStack(spacing: 10) {
            icon.image(20)
            Text(title).font(.system(size: 15, weight: .medium))
            Spacer(minLength: 0)
        }
        .foregroundStyle(on ? LBColor.accentText : .white)
        .padding(.horizontal, 14)
        .frame(width: 210, height: 44)
        .contentShape(Rectangle())
    }
}

/// One row over the deck: "Lv 4", the level bar, and "128 words seen" at the row's end, where it
/// never crowds a card's timer. EXP arrives at the level (`LevelPill`), which opens Progress; the
/// count opens Your words and updates when a word is seen for the first time.
private struct FeedTopBar: View {
    @Environment(AppModel.self) private var app
    let onProgress: () -> Void
    let onWords: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            LevelPill(onProgress: onProgress)
            wordsSeen
        }
        .padding(.horizontal, 22)
        .frame(height: LBLayout.feedTopBar)
    }

    private var wordsSeen: some View {
        // The number updates during playback. Keep its tap target still through the change.
        Button(action: onWords) {
            HStack(spacing: 4) {
                Text("\(app.wordsSeen)")
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(app.wordsSeen == 1 ? "word seen" : "words seen")
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white.opacity(0.85))
            .frame(height: LBLayout.feedTopBar)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .fixedSize()
        .accessibilityLabel("\(app.wordsSeen) unique words seen. Your words")
        .accessibilityIdentifier("words-seen")
    }
}

/// The gain briefly takes the level's place. The bar and word count never move.
private struct LevelPill: View {
    @Environment(AppModel.self) private var app
    let onProgress: () -> Void
    @State private var gain: AppModel.ExpGain?
    @State private var pulse: UUID?
    private let labelWidth: CGFloat = 58

    var body: some View {
        Button(action: onProgress) {
            HStack(spacing: 10) {
                Text("Lv \(app.expLevel)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .monospacedDigit()
                    .frame(width: labelWidth, alignment: .leading)
                    .opacity(gain == nil ? 1 : 0)
                LevelBar(progress: app.expProgress, pulse: pulse)
            }
            .frame(height: LBLayout.feedTopBar)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Level \(app.expLevel), \(app.exp) EXP")
        .accessibilityIdentifier("level-pill")
        .overlay(alignment: .leading) {
            if let gain {
                Text("+\(gain.amount) EXP")
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(.white)
                    .frame(width: labelWidth, alignment: .leading)
                    .allowsHitTesting(false)
                    .accessibilityLabel("Plus \(gain.amount) EXP")
                    .accessibilityIdentifier("exp-pop")
                    .onChange(of: gain.id, initial: true) {
                        CardHapticTrace.shared.mark("expShown-\(gain.amount)")
                    }
                    .transition(.opacity)
            }
        }
        .onChange(of: app.bannerUp ? nil : app.expGain) { _, award in
            guard let award else { return }
            app.expGain = nil
            let amount = (gain?.amount ?? 0) + award.amount
            pulse = award.id
            withAnimation(.easeOut(duration: 0.12)) { gain = AppModel.ExpGain(amount: amount) }
            if app.expLevel > Exp.level(for: app.exp - award.amount) { Haptics.levelTop() } else { Haptics.exp() }
        }
        .task(id: gain?.id) {
            guard gain != nil else { return }
            try? await Task.sleep(for: .seconds(1.25))
            if Task.isCancelled { return }
            withAnimation(.easeOut(duration: 0.16)) { gain = nil }
        }
    }
}

/// One band of light crosses the track per award. No animation runs at rest.
private struct LevelBar: View {
    @Environment(\.cardsStill) private var still
    let progress: Double
    let pulse: UUID?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18))
                Capsule().fill(.white)
                    .scaleEffect(x: progress, anchor: .leading)
                    .animation(still ? nil : .easeOut(duration: 0.36), value: progress)
                if !still {
                    LinearGradient(colors: [.clear, LBColor.spillBlue, .white, LBColor.spillRed, .clear],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: 58)
                        .keyframeAnimator(initialValue: CGFloat(-60), trigger: pulse) { light, x in
                            light.offset(x: x)
                        } keyframes: { _ in
                            MoveKeyframe(-60)
                            LinearKeyframe(proxy.size.width, duration: 0.8)
                        }
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: 3)
        .frame(maxWidth: .infinity)
    }
}

/// One short line over the feed, such as "Too fast. That one didn't count." It shares the top of
/// the screen with the day banner, so a notice that comes while the banner is up or on its way waits
/// until the banner has gone.
private struct NoticeView: View {
    @Environment(AppModel.self) private var app
    let model: FeedViewModel
    @State private var shown: FeedViewModel.Notice?
    /// A notice that came while the day banner had the top.
    @State private var parked: FeedViewModel.Notice?
    @State private var count = 0

    private var bannerBusy: Bool { app.dayStart != nil || app.bannerUp || app.bannerWaiting }

    var body: some View {
        ZStack {
            if let shown {
                VStack(spacing: 3) {
                    Text(shown.title)
                        .font(.system(size: 15, weight: .semibold))
                    if let detail = shown.detail {
                        Text(detail)
                            .font(.system(size: 13))
                            .foregroundStyle(LBColor.text.opacity(0.8))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .foregroundStyle(LBColor.text)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(LBColor.sheetRow, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .transition(.asymmetric(insertion: .scale(scale: 0.94).combined(with: .opacity), removal: .opacity))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("notice")
            }
        }
        // Keep the first tip small and above the speaker.
        .padding(.top, LBLayout.feedTopBar + 8)
        .padding(.leading, 108)
        .padding(.trailing, LBFeed.controlInset)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .allowsHitTesting(false)
        // The first bang's notice is set before the feed is drawn, so one already waiting shows too.
        .onAppear { show(model.notice) }
        .onChange(of: model.notice) { _, notice in show(notice) }
        .onChange(of: bannerBusy) { _, busy in
            guard !busy, let notice = parked else { return }
            parked = nil
            show(notice)
        }
    }

    private func show(_ notice: FeedViewModel.Notice?) {
        guard let notice else { return }
        model.notice = nil
        if bannerBusy {
            parked = notice
            return
        }
        withAnimation(LBMotion.pop) { shown = notice }
        count += 1
        let mine = count
        Task {
            try? await Task.sleep(for: .seconds(notice.seconds))
            // A newer notice keeps its own time on screen.
            guard mine == count else { return }
            withAnimation(LBMotion.leave) { shown = nil }
        }
    }
}
