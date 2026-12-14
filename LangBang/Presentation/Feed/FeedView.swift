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
    @State private var flights = DotFlights()

    var body: some View {
        // The tab bar's top edge, read before the pages ignore the safe area.
        GeometryReader { proxy in
            feed.environment(\.feedBottomInset, proxy.safeAreaInsets.bottom)
                .environment(\.feedTopInset, proxy.safeAreaInsets.top)
        }
        .environment(\.cardFace, LBFeed.cardFace)
        .toolbar(model.hidesTabBar ? .hidden : .visible, for: .tabBar)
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
                HandRow(model: model, flights: flights, clip: clip, showTools: $showTools)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .transition(.opacity)
            }

            if let word = model.card, let clip = model.activePage?.clip {
                NewWordCard(model: model, wordID: word, clip: clip)
                    .id(word)
            }

            FeedTopBar(onProgress: { showProgress = true }, onWords: onWords)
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
        // Topics change here or in Settings; either way the feed starts over.
        .onChange(of: app.topics) { _, _ in model.restart() }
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
        .onChange(of: showTopics || showProgress || more != nil) { _, covered in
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: FeedViewModel
    let flights: DotFlights
    @State private var drag: CGSize = .zero

    var body: some View {
        let behind = min(LBFeed.behindCount, model.activePage?.clip == nil ? 0 : model.clipsLeft)
        ZStack {
            ForEach((1...LBFeed.behindCount).reversed(), id: \.self) { depth in
                BehindCard(depth: depth)
                    .opacity(depth <= behind ? 1 : 0)
            }
            if let page = model.activePage, let clip = page.clip {
                ClipPage(model: model, page: page, clip: clip, isActive: true) { frame in
                    flights.launch(from: frame, still: reduceMotion)
                }
                .id(page.id)
                .offset(x: drag.width * 0.4, y: drag.height)
                .rotationEffect(.degrees(Double(drag.width) * 0.05))
                .gesture(throwing, including: model.locksScroll ? .subviews : .all)
                .transition(reduceMotion ? .opacity : .cutSmear)
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .timingCurve(0.22, 1, 0.36, 1, duration: 0.36), value: model.activeID)
        .animation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.32), value: behind)
    }

    private var throwing: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { drag = $0.translation }
            .onEnded { value in
                let up = min(value.translation.height, value.predictedEndTranslation.height)
                if up < -LBFeed.throwDistance {
                    drag = .zero
                    model.advance()
                } else {
                    if value.translation.height > LBFeed.throwDistance { model.retreat() }
                    withAnimation(.spring(duration: 0.42, bounce: 0.45)) { drag = .zero }
                }
            }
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
            .environment(\.cutProgress, progress)
            .scaleEffect(leaving ? 1 : 1 - LBFeed.behindShrink * progress)
            .offset(y: leaving ? -900 * progress : LBFeed.behindDrop * progress)
            .rotationEffect(.degrees(leaving ? -8 * progress : 0))
            .opacity(1 - progress)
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
                        .animation(.timingCurve(0.4, 0, 1, 1, duration: 0.22)))
    }
}

/// Under the deck: "14 left in this round", your word's card in hand on the left, the tools button
/// and Banger on the right.
private struct HandRow: View {
    @Environment(AppModel.self) private var app
    let model: FeedViewModel
    let flights: DotFlights
    let clip: Clip
    @Binding var showTools: Bool
    @State private var bangs = 0

    var body: some View {
        VStack(spacing: 14) {
            Text(model.clipsLeft == 0 ? "Last one" : "\(model.clipsLeft) left in this round")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
                .monospacedDigit()
                .contentTransition(.numericText())
                .accessibilityIdentifier("clips-left")
            HStack(spacing: 12) {
                if let word = model.handWord, let content = app.card(for: word) {
                    HandCard(content: content, lit: flights.landed, flights: flights) { model.openHandWord() }
                }
                Spacer(minLength: 0)
                Button { showTools.toggle() } label: {
                    LBIcon.more.image(20)
                        .frame(width: LBFeed.tools, height: LBFeed.tools)
                        .spillGlass(Circle(), on: showTools)
                }
                .buttonStyle(PressStyle(scale: 0.94))
                .accessibilityLabel("Clip tools")
                .accessibilityIdentifier("clip-tools")
                banger
            }
            .padding(.horizontal, 20)
        }
        .padding(.bottom, 12)
    }

    @ViewBuilder private var banger: some View {
        let hot = app.isBanger(clip.id)
        let placement = LBFeed.bangerPlacement
        Button {
            bangs += 1
            if !hot { Haptics.tap() }
            withAnimation(LBMotion.press) { app.toggleBanger(clip.id) }
        } label: {
            let icon = LBIcon.banger.image(placement == .button ? 30 : 26)
                .iconPress(.banger, trigger: bangs)
                .spillSplit(hot ? 1 : 0)
            if placement == .button {
                icon.frame(width: LBFeed.banger, height: LBFeed.banger)
                    .spillGlass(Circle(), on: hot)
            } else {
                icon.foregroundStyle(.white)
                    .frame(width: LBFeed.bangerIcon, height: LBFeed.bangerIcon)
                    .contentShape(Circle())
            }
        }
        .buttonStyle(PressStyle(scale: 0.92))
        .accessibilityLabel(hot ? "Banger, pressed" : "Banger")
        .accessibilityIdentifier("banger")
    }
}

/// Your word's card in hand: a dot, the word, and ten pips that fill one each time it is heard.
/// A tap opens the dictionary on it.
private struct HandCard: View {
    let content: CardContent
    let lit: Int
    let flights: DotFlights
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                Circle().fill(LBColor.accent).frame(width: 6, height: 6)
                Text(content.written)
                    .font(LBFont.japanese(18, weight: .heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(8), spacing: 4), count: 5), spacing: 4) {
                    ForEach(0..<LBFeed.pips, id: \.self) { index in
                        Circle()
                            .fill(index < lit ? LBColor.accent : .white.opacity(0.18))
                            .frame(width: 8, height: 8)
                            .scaleEffect(index == lit - 1 ? 1.15 : 1)
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(DotFlights.space)) } action: {
                                flights.pips[index] = $0
                            }
                    }
                }
                .frame(width: 56)
                .animation(.spring(duration: 0.26, bounce: 0.5), value: lit)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(width: LBFeed.handWidth, height: LBFeed.handHeight, alignment: .leading)
            .background(LBColor.handCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
            }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(content.written), \(content.meaning). Heard \(lit) times")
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
            .padding(.trailing, 20)
            .padding(.bottom, 12 + LBFeed.handHeight + 10)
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
/// count opens Your words and bumps when a word is seen for the first time.
private struct FeedTopBar: View {
    @Environment(AppModel.self) private var app
    @Environment(\.cardsStill) private var still
    let onProgress: () -> Void
    let onWords: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            LevelPill(onProgress: onProgress)
            wordsSeen
        }
        .padding(.horizontal, 22)
        .frame(height: 36)
        .padding(.top, 4)
    }

    private var wordsSeen: some View {
        // Read on the main actor: the keyframe content below runs in a Sendable closure.
        let still = self.still
        return Button(action: onWords) {
            HStack(spacing: 4) {
                Text("\(app.wordsSeen)")
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("words seen")
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white.opacity(0.62))
            .frame(height: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .fixedSize()
        // A new word's card lands here: the count takes it with a small bump.
        .keyframeAnimator(initialValue: 1.0, trigger: app.wordsSeen) { pill, scale in
            pill.scaleEffect(still ? 1 : scale)
        } keyframes: { _ in
            CubicKeyframe(1.16, duration: 0.12)
            SpringKeyframe(1, duration: 0.36, spring: .bouncy)
        }
        .accessibilityLabel("\(app.wordsSeen) unique words seen. Your words")
        .accessibilityIdentifier("words-seen")
    }
}

/// The level, flat: "Lv 4" and a thin bar filling toward the next level. EXP arriving in it: a glass
/// "+10 EXP" chip slides down out of the row and counts up, holds a beat, then slides back up into
/// it; the row takes a small bump, the bar lights with the red and blue split and fills, a few sparks
/// fly off it and the phone ticks. A level up throws a bigger burst and the number rolls over. EXP
/// that arrives while a chip is out adds to it, so a right answer and the round's +50 read as one
/// +70. Reduce Motion fades the chip in and out and keeps the bar and the haptic.
private struct LevelPill: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onProgress: () -> Void
    /// The EXP the row shows. It catches up with the learner's real EXP as the chip lands, so the
    /// bar fills when the points arrive and not before. Nil means "show the real EXP".
    @State private var shownExp: Int?
    /// EXP on the chip that hasn't landed yet, and the number the chip shows on its way up to it.
    @State private var pending = 0
    @State private var counted = 0
    @State private var out = false
    @State private var lit = false
    @State private var hits = 0
    @State private var sparks = 0
    @State private var levelUps = 0
    @State private var run: Task<Void, Never>?

    var body: some View {
        let exp = shownExp ?? app.exp
        Button(action: onProgress) {
            HStack(spacing: 10) {
                Text("Lv \(Exp.level(for: exp))")
                    .font(.expanded(15))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                LevelBar(progress: Exp.progress(for: exp), lit: lit)
            }
            .frame(height: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .keyframeAnimator(initialValue: 1.0, trigger: hits) { row, scale in
            row.scaleEffect(scale, anchor: .leading)
        } keyframes: { _ in
            CubicKeyframe(1.06, duration: 0.09)
            SpringKeyframe(1, duration: 0.4, spring: .bouncy)
        }
        .bangBurst(trigger: sparks, pieces: 6, reach: 38)
        .bangBurst(trigger: levelUps, pieces: 16, reach: 80)
        .accessibilityLabel("Level \(Exp.level(for: exp)), \(exp) EXP")
        .accessibilityIdentifier("level-pill")
        // Outside the button's own element, so VoiceOver and the UI tests can read it.
        .background(alignment: .bottomLeading) { chip }
        .onChange(of: app.expGain) { _, gain in
            guard let gain else { return }
            app.expGain = nil
            arrive(gain.amount)
        }
    }

    private var chip: some View {
        HStack(spacing: 3) {
            Text("+\(counted)")
                .font(.system(size: 13, weight: .heavy))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(counted)))
            Text("EXP")
                .font(.system(size: 11, weight: .bold))
        }
        .spillSplit()
        .padding(.horizontal, 9)
        .frame(height: 24)
        .spillGlass(Capsule())
        .fixedSize()
        .scaleEffect(out || reduceMotion ? 1 : 0.6, anchor: .top)
        .offset(y: out || reduceMotion ? LevelPill.drop : 0)
        .opacity(out ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Plus \(pending) EXP")
        .accessibilityIdentifier(out ? "exp-pop" : "exp-pop-hidden")
    }

    /// How far below the row the chip hangs while it is out.
    private static let drop: CGFloat = 28

    private func arrive(_ amount: Int) {
        if shownExp == nil { shownExp = app.exp - amount }
        let from = pending
        pending += amount
        run?.cancel()
        run = Task { await play(from: from) }
    }

    private func play(from: Int) async {
        let target = pending
        // The day banner covers the top bar; the points wait for it so they are seen arriving.
        while app.bannerUp {
            try? await Task.sleep(for: .milliseconds(100))
            if Task.isCancelled { return }
        }
        // The chip's first frame already has points on it, never "+0".
        counted = from + max(1, (target - from) / 4)
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.34, bounce: 0.45)) { out = true }
        // Counting up in four quick steps reads as points piling on.
        for step in 2...4 {
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 60))
            if Task.isCancelled { return }
            withAnimation(.snappy(duration: 0.12)) { counted = from + (target - from) * step / 4 }
        }
        try? await Task.sleep(for: .milliseconds(750))
        if Task.isCancelled { return }
        // Back up into the row, quick and accelerating, like it was swallowed.
        withAnimation(reduceMotion ? LBMotion.leave : .timingCurve(0.5, 0, 0.75, 0.4, duration: 0.2)) { out = false }
        try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 170))
        if Task.isCancelled { return }
        let before = Exp.level(for: shownExp ?? app.exp)
        let after = Exp.level(for: app.exp)
        withAnimation(LBMotion.arrive) {
            shownExp = nil
            lit = true
        }
        pending = 0
        if !reduceMotion {
            hits += 1
            if after > before { levelUps += 1 } else { sparks += 1 }
        }
        if after > before { Haptics.levelTop() } else { Haptics.exp() }
        try? await Task.sleep(for: .milliseconds(420))
        withAnimation(.easeOut(duration: 0.3)) { lit = false }
        counted = 0
    }
}

/// The level's progress as a thin flat bar. Lit, as EXP lands, it glows with the red and blue split.
private struct LevelBar: View {
    let progress: Double
    var lit = false

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18))
                Capsule().fill(.white)
                    .frame(width: proxy.size.width * progress)
                    .spillSplit(lit ? 1.5 : 0)
                    .animation(LBMotion.arrive, value: progress)
            }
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
                            .font(.system(size: 14))
                            .foregroundStyle(LBColor.textMuted)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .foregroundStyle(LBColor.text)
                .padding(.horizontal, 16)
                .padding(.vertical, shown.detail == nil ? 10 : 12)
                .frame(maxWidth: 320)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .background(LBColor.chip, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .transition(.asymmetric(insertion: .scale(scale: 0.94).combined(with: .opacity), removal: .opacity))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("notice")
            }
        }
        .padding(.top, LBFeed.deckTop + 14)
        .frame(maxWidth: .infinity)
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
