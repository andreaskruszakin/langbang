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
    @State private var showProgress = false
    @State private var openedMore = false
    @State private var showRound = false
    @State private var flights = DotFlights()
    @State private var deckTarget: CGPoint?
    @Namespace private var journey
    @Environment(\.cardsStill) private var still

    var body: some View {
        // The tab bar's top edge, read before the pages ignore the safe area.
        GeometryReader { proxy in
            feed.environment(\.feedBottomInset, proxy.safeAreaInsets.bottom)
                .environment(\.feedTopInset, proxy.safeAreaInsets.top)
        }
        .environment(\.cardFace, LBFeed.cardFace)
        .environment(\.wordJourney, still ? nil : journey)
        .animation(still ? nil : LBMotion.arrive, value: model.hidesTabBar)
    }

    private var feed: some View {
        ZStack(alignment: .top) {
            LBColor.ink.ignoresSafeArea()
            if let page = model.activePage, page.clip == nil {
                fullPage(page)
            }
            // The card exits through the top of the deck, below the level row.
            Deck(model: model, flights: flights, showingProgress: showProgress)
                .accessibilityHidden(model.toolsOpen)
                .overlay {
                    if model.toolsOpen, let clip = model.activePage?.clip {
                        ClipTools(model: model, clip: clip)
                            .transition(.opacity)
                    }
                }
                .padding(.bottom, LBFeed.deckBottom + (model.card == nil ? 0 : LBFeed.barHeight))
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: LBFeed.corner, topTrailingRadius: LBFeed.corner))
                .padding(.horizontal, LBFeed.inset)
                .padding(.top, LBFeed.deckTop)

            if let clip = model.activePage?.clip {
                HandRow(model: model, flights: flights, clip: clip, showRound: $showRound)
                    .padding(.bottom, model.card == nil ? 0 : LBFeed.barHeight)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .disabled(model.card != nil || model.preview != nil || model.leavingID != nil || model.returningID != nil)
                    .accessibilityHidden(model.card != nil || model.preview != nil)
                    .transition(.opacity)
            }

            if let word = model.card, let clip = model.activePage?.clip {
                NewWordCard(model: model, wordID: word, clip: clip, destination: flights.stamp)
                    .id(word)
            }

            FeedTopBar(deckTarget: $deckTarget, onProgress: { showProgress = true }, onWords: onWords)
                .accessibilityHidden(model.toolsOpen)
                .allowsHitTesting(!model.toolsOpen)
            NoticeView(model: model)
            CelebrationStamp()
            if model.preview == nil { DotFlightLayer(flights: flights) }
        }
        .coordinateSpace(name: DotFlights.space)
        .animation(LBMotion.press, value: model.card == nil)
        .onChange(of: model.activeID) { old, new in
            model.activeChanged(from: old, to: new)
        }
        .onChange(of: app.tab) { _, tab in
            if tab != .watch { model.toolsOpen = false }
        }
        .onChange(of: model.round?.number) { _, _ in flights.reset() }
        .onChange(of: model.exampleCount) { previous, count in
            guard count > previous, let clip = model.round?.counted.last else { return }
            flights.launch(clipID: clip.id, index: count - 1, still: still)
        }
        // Changing topics in Settings restarts the round.
        .onChange(of: app.topics) { _, topics in if !topics.isEmpty { model.restart() } }
        .task(id: model.card) {
            guard app.options.openMore, !openedMore, model.card == nil, model.activePage?.clip != nil else { return }
            openedMore = true
            model.toolsOpen = true
        }
        .sheet(isPresented: $showProgress) { ProgressSheet() }
        .sheet(isPresented: $showRound) { RoundSummary(model: model) }
        .onChange(of: showProgress || showRound) { _, covered in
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
        case .tests: TestPage(model: model, page: page, isActive: true, deckTarget: deckTarget).id(page.id)
        case .roundEnd: RoundEndPage(model: model).id(page.id)
        case .clip: EmptyView()
        }
    }
}

extension EnvironmentValues {
    @Entry var wordJourney: Namespace.ID? = nil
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
    @Environment(AppModel.self) private var app
    @Environment(\.cardsStill) private var reduceMotion
    let model: FeedViewModel
    let flights: DotFlights
    let showingProgress: Bool
    @State private var drag: CGSize = .zero
    @State private var dragStart: ContinuousClock.Instant?
    @State private var drawingBack = false
    @GestureState private var dragging = false

    var body: some View {
        GeometryReader { proxy in
            stack(height: proxy.size.height)
                .onChange(of: model.leavingID, initial: true) { _, page in
                    guard let page else { return }
                    // Finish the same pull for a flick and for hands-free. Removing the
                    // player first loses its last frame before Metal can sample it.
                    withAnimation(reduceMotion ? nil : .timingCurve(0.28, 0.08, 0.5, 1, duration: 0.36)) {
                        if !reduceMotion { drag.height = -proxy.size.height - 36 }
                    } completion: {
                        drag = .zero
                        model.completeThrow(page)
                    }
                }
                .onChange(of: model.returningID) { _, page in
                    guard let page else { return }
                    let remaining = 1 - min(1, drag.height / max(1, proxy.size.height))
                    withAnimation(reduceMotion ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: 0.18 + remaining * 0.2)) {
                        drag = CGSize(width: 0, height: proxy.size.height)
                    } completion: {
                        drawingBack = false
                        drag = .zero
                        model.completeRetreat(page)
                    }
                }
                .task(id: model.previousClip?.id) {
                    guard let clip = model.previousClip?.clip, let url = app.library.videoURL(for: clip) else { return }
                    _ = await FrameCache.shared.frame(url: url, seconds: 0)
                }
        }
    }

    private func stack(height: CGFloat) -> some View {
        let pull = reduceMotion ? 0 : min(1, max(0, -drag.height / LBFeed.throwDistance))
        let cover = max(0, min(1, 1 + drag.height / max(1, height - 2 * LBFeed.behindDrop)))
        let previous = drawingBack && !reduceMotion ? model.previousClip : nil
        let back = previous == nil ? 0 : min(1, max(0, drag.height / max(1, height)))
        let pages = (previous.map { [$0] } ?? []) + model.deck
        return ZStack {
            // The first two pages share one identity path. Moving to the front must not
            // tear down the AVPlayerLayer that just decoded the next speaker.
            ForEach(Array(pages.enumerated().reversed()), id: \.element.id) { slot, page in
                if let clip = page.clip {
                    let index = slot - (previous == nil ? 0 : 1)
                    let front = index == 0
                    let arriving = index < 0
                    let depth = arriving ? 0 : front ? back : CGFloat(index) - pull + back
                    let lifting = front && drag.height < 0
                    Group {
                        if index < 2 {
                            ClipPage(model: model, page: page, clip: clip, isActive: front,
                                     cover: arriving || reduceMotion ? 0 : front ? back : cover,
                                     returning: arriving) { frame in
                                flights.origins[clip.id] = frame
                            }
                            .modifier(DragFrost(amount: arriving ? 1 - back : front ? max(pull, progressFrost) : 0))
                            .animation(.easeOut(duration: showingProgress ? 0.32 : 0.2), value: progressFrost)
                            .gesture(throwing, including: !front || model.locksScroll ? .subviews : .all)
                            .overlay {
                                RoundedRectangle(cornerRadius: LBFeed.corner, style: .continuous)
                                    .fill(.black.opacity(min(0.85, 0.55 * depth)))
                                    .allowsHitTesting(false)
                            }
                        } else {
                            preview(clip, depth: depth)
                        }
                    }
                    .opacity(index == LBFeed.behindCount ? 1 - back : 1)
                    .scaleEffect(1 - LBFeed.behindShrink * depth, anchor: .bottom)
                    .offset(x: lifting || arriving ? drag.width * 0.4 : 0,
                            y: arriving ? (back - 1) * (height + 36) : lifting ? drag.height : LBFeed.behindDrop * depth)
                    .rotationEffect(.degrees(arriving ? -4 * (1 - back) : lifting ? rotation : 0))
                    .allowsHitTesting(front && model.leavingID == nil && model.returningID == nil)
                    .accessibilityHidden(!front)
                    .transition(reduceMotion ? .opacity : .identity)
                    .zIndex(-Double(index))
                }
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : nil, value: model.activeID)
        .onChange(of: dragging) { _, held in
            model.holdingDeck = held
            if !held, dragStart != nil {
                // System interruption: the gesture ended without delivering onEnded.
                dragStart = nil
                cancelDrag()
            }
        }
    }

    // Hold the swipe's crest just above the sheet without moving or counting the card.
    private var progressFrost: CGFloat { showingProgress && !reduceMotion ? 0.84 : 0 }

    private func cancelDrag() {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
            drag = .zero
        } completion: {
            if drag == .zero { drawingBack = false }
        }
    }

    private var rotation: Double {
        Double(drag.width) * 0.05 + (reduceMotion ? 0 : min(0, drag.height + LBFeed.throwDistance) * 0.01)
    }

    private func preview(_ clip: Clip, depth: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: LBFeed.corner, style: .continuous)
        return LBColor.deckBehind
            .overlay {
                GeometryReader { proxy in
                    // Reveal the speaker near the upper third first, then uncover the full frame.
                    let covered = max(0, proxy.size.height + min(0, drag.height) - LBFeed.behindDrop * 2)
                    ClipFrame(url: app.library.videoURL(for: clip), seconds: 0)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .offset(y: reduceMotion ? 0 : covered * 0.74)
                        .opacity(max(0.18, 1 - 0.55 * depth))
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.12), lineWidth: 0.5))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var throwing: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($dragging) { _, held, _ in held = true }
            .onChanged { value in
                guard !model.locksScroll else { return }
                if dragStart == nil { dragStart = .now }
                drawingBack = value.translation.height > 0 && model.previousClip != nil
                drag = value.translation
            }
            .onEnded { value in
                // A held card can retain the velocity of the last move. Only a quick
                // flick can throw it before the finger crosses the distance threshold.
                let quick = dragStart.map { $0.duration(to: .now) < .milliseconds(250) } ?? false
                dragStart = nil
                let flick = quick && value.velocity.height < -450
                if value.translation.height < -LBFeed.throwDistance || flick {
                    model.throwClip()
                } else if drawingBack && (value.translation.height > LBFeed.throwDistance || (quick && value.velocity.height > 450)) {
                    model.retreat()
                } else { cancelDrag() }
            }
    }
}

/// The same pull drives the glass under a finger and through the automatic throw.
private struct DragFrost: AnimatableModifier {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func body(content: Content) -> some View {
        content.environment(\.cutProgress, Double(amount) * 0.88)
    }
}

extension EnvironmentValues {
    /// How far into a cut the clip card is, 0 when it isn't in one.
    @Entry var cutProgress: Double = 0
}

/// Keep the remaining clip count beside the word, clear of both the subtitles and the scrubber.
private struct HandRow: View {
    @Environment(AppModel.self) private var app
    let model: FeedViewModel
    let flights: DotFlights
    let clip: Clip
    @Binding var showRound: Bool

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
                model.toolsOpen = false
                showRound = true
            }
            Button {
                Haptics.tap()
                model.toolsOpen.toggle()
            } label: {
                LBIcon.more.image(20)
                    .frame(width: LBFeed.tools, height: LBFeed.tools)
                    .studyControl(Circle(), selected: model.toolsOpen)
            }
            .buttonStyle(PressStyle(scale: 0.94))
            .accessibilityLabel("Clip tools")
            .accessibilityAddTraits(model.toolsOpen ? .isSelected : [])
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
            model.toolsOpen = false
            if hot { app.toggleBanger(clip.id) } else { model.bang(clip) }
        } label: {
            let side = placement == .button ? LBFeed.banger : LBFeed.bangerIcon
            let size: CGFloat = placement == .button ? 30 : 26
            LBIcon.banger.image(size)
                .padding(4)
                .refractedMark(phase: 0.46, scale: size / 62, inverted: hot)
                .iconPress(.banger, trigger: hot ? 1 : 0)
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
            HStack(spacing: 8) {
                if let content {
                    WordStamp(wordID: content.wordID, content: content)
                        .keyframeAnimator(initialValue: 1.0, trigger: still ? 0 : lit) { stamp, scale in
                            stamp.scaleEffect(scale)
                        } keyframes: { _ in
                            LinearKeyframe(1.12, duration: 0.09)
                            SpringKeyframe(1, duration: 0.24, spring: .snappy)
                        }
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(DotFlights.space)) } action: {
                            flights.stamp = $0
                        }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(content?.written ?? "Review")
                        .font(LBFont.japanese(18, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(remaining)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(LBColor.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(8), spacing: 4), count: 5), spacing: 4) {
                    ForEach(0..<LBFeed.pips, id: \.self) { index in
                        Group {
                            if index < lit {
                                RefractedDot(size: 8)
                            } else {
                                Circle().fill(.white.opacity(0.18))
                            }
                        }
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
            .padding(.horizontal, 10)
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

/// The drawing on the dealt card identifies it between speakers. A check uses its back.
struct WordStamp: View {
    @Environment(\.wordJourney) private var journey
    let wordID: String
    var content: CardContent?

    var body: some View {
        if let journey {
            stamp.matchedGeometryEffect(id: wordID, in: journey, properties: .position)
        } else {
            stamp
        }
    }

    private var stamp: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return ZStack {
            if let content {
                StampedDrawing(art: content.art, status: content.status, size: 26,
                               tilt: CardFinish.stillTilt, face: .dark)
            } else {
                BangMark(height: 20, color: .white).bangLight(height: 20)
            }
        }
        .frame(width: LBFeed.stampWidth, height: LBFeed.stampHeight)
        .background(LBColor.inkRaised, in: shape)
        .overlay(shape.strokeBorder(.white.opacity(0.2), lineWidth: 0.5))
        .rotationEffect(.degrees(LBCard.restLean))
        .accessibilityHidden(true)
    }
}

/// The flame and level open the same progress sheet. The mini deck still opens Your words.
private struct FeedTopBar: View {
    @Environment(AppModel.self) private var app
    @Binding var deckTarget: CGPoint?
    let onProgress: () -> Void
    let onWords: () -> Void

    var body: some View {
        HStack(spacing: LBLayout.headerGap) {
            LevelPill(onProgress: onProgress)
            wordsSeen
            streak
        }
        .padding(.horizontal, LBLayout.headerInset)
        .frame(height: LBLayout.feedTopBar)
    }

    private var streak: some View {
        let days = app.streak
        return Button(action: onProgress) {
            HStack(spacing: 4) {
                Flame(lit: app.today.clips > 0)
                    .frame(width: 18, height: 24)
                Text("\(days)")
                    .font(.system(size: 14, weight: .semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(LBColor.textMuted)
            }
            .foregroundStyle(LBColor.text)
            .frame(minWidth: 48, minHeight: LBLayout.feedTopBar, alignment: .trailing)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .fixedSize()
        .accessibilityLabel("Your progress")
        .accessibilityValue(days == 0 ? "No days yet" : days == 1 ? "One day" : "\(days) days in a row")
        .accessibilityHint("Shows your streak, daily goal and stickers")
        .accessibilityIdentifier("streak-progress")
    }

    private var wordsSeen: some View {
        // The number updates during playback. Keep its tap target still through the change.
        Button(action: onWords) {
            HStack(spacing: 4) {
                MiniDeck(count: app.wordsSeen)
                    .onGeometryChange(for: CGPoint.self) { proxy in
                        let frame = proxy.frame(in: .named(DotFlights.space))
                        return CGPoint(x: frame.midX, y: frame.midY)
                    } action: { deckTarget = $0 }
                Text("\(app.wordsSeen)")
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(app.wordsSeen == 1 ? "word seen" : "words seen")
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white.opacity(0.85))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(width: LBLayout.wordsWidth, height: LBLayout.feedTopBar, alignment: .trailing)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .fixedSize()
        .accessibilityLabel("\(app.wordsSeen) unique words seen. Your words")
        .accessibilityIdentifier("words-seen")
    }
}

/// A fixed footprint keeps the level bar still as a new word joins the collection.
private struct MiniDeck: View {
    let count: Int
    @Environment(\.cardsStill) private var still

    var body: some View {
        ZStack {
            ForEach(0..<3) { depth in
                RoundedRectangle(cornerRadius: 3)
                    .fill(.white.opacity([0.24, 0.5, 1][depth]))
                    .frame(width: 12, height: 16)
                    .overlay {
                        if depth == 2 { BangMark(height: 9, color: LBColor.ink) }
                    }
                    .rotationEffect(.degrees(Double(depth - 1) * 12))
                    .offset(x: CGFloat(depth - 1) * 4)
                    .opacity(depth >= 3 - max(count, 1) ? (count == 0 ? 0.45 : 1) : 0)
            }
        }
        .frame(width: 24, height: 22)
        .keyframeAnimator(initialValue: CGFloat(1), trigger: still ? 0 : count) { deck, scale in
            deck.scaleEffect(scale)
        } keyframes: { _ in
            LinearKeyframe(1.14, duration: 0.1)
            SpringKeyframe(1, duration: 0.24, spring: .snappy)
        }
        .accessibilityHidden(true)
    }
}

/// The gain briefly takes the level's place. The bar and word count never move.
private struct LevelPill: View {
    @Environment(AppModel.self) private var app
    let onProgress: () -> Void
    @State private var gain: AppModel.ExpGain?
    @State private var pulse: UUID?

    var body: some View {
        Button(action: onProgress) {
            HStack(spacing: LBLayout.headerGap) {
                Text("Lv \(app.expLevel)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .monospacedDigit()
                    .frame(width: LBLayout.levelWidth, alignment: .leading)
                    .opacity(gain == nil ? 1 : 0)
                FrostTrack(progress: app.expProgress, trigger: pulse)
                    .frame(height: LBLayout.trackHeight)
                    .frame(maxWidth: .infinity)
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
                    .frame(width: LBLayout.levelWidth, alignment: .leading)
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
