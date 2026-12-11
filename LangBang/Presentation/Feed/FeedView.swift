import SwiftUI

/// The vertical feed: one page per clip, test run or round end, swipe up for the next. Cards,
/// tests and the round end hold the feed still until they are done, and hide the tab bar.
struct FeedView: View {
    @Environment(AppModel.self) private var app
    @Bindable var model: FeedViewModel
    let onWords: () -> Void
    @State private var showTopics = false
    @State private var showProgress = false
    @State private var more: Clip?
    @State private var openedMore = false

    var body: some View {
        // The tab bar's top edge, read before the pages ignore the safe area, so a clip's bottom
        // row and progress line sit just above the bar.
        GeometryReader { proxy in
            feed.environment(\.feedBottomInset, proxy.safeAreaInsets.bottom)
                .environment(\.feedTopInset, proxy.safeAreaInsets.top)
        }
        .toolbar(model.hidesTabBar ? .hidden : .visible, for: .tabBar)
        .animation(LBMotion.arrive, value: model.hidesTabBar)
    }

    private var feed: some View {
        ZStack(alignment: .top) {
            LBColor.ink.ignoresSafeArea()
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(model.pages) { page in
                        page.view(model: model, isActive: page.id == model.activeID, onMore: { more = $0 })
                            .containerRelativeFrame([.horizontal, .vertical])
                            .id(page.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $model.activeID)
            .scrollIndicators(.hidden)
            .scrollDisabled(model.locksScroll)
            .ignoresSafeArea()
            .onChange(of: model.activeID) { old, new in model.activeChanged(from: old, to: new) }

            if let word = model.card, let clip = model.activePage?.clip {
                NewWordCard(model: model, wordID: word, clip: clip)
                    .id(word)
            }

            FeedTopBar(onTopics: { showTopics = true }, onProgress: { showProgress = true }, onWords: onWords)
            NoticeView(model: model)
            CelebrationStamp()
        }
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
}

extension EnvironmentValues {
    /// How far above the screen's bottom edge the feed's bottom row and progress line sit: the tab
    /// bar's height while it shows, the home indicator's when it hides.
    @Entry var feedBottomInset: CGFloat = 34
    /// The status bar's height over the feed, under which the top bar starts.
    @Entry var feedTopInset: CGFloat = 59
}

private extension FeedViewModel.Page {
    @ViewBuilder func view(model: FeedViewModel, isActive: Bool, onMore: @escaping (Clip) -> Void) -> some View {
        switch kind {
        case .clip(let clip): ClipPage(model: model, page: self, clip: clip, isActive: isActive, onMore: onMore)
        case .tests: TestPage(model: model, page: self, isActive: isActive)
        case .roundEnd: RoundEndPage(model: model)
        }
    }
}

/// The topic chip on the left; on the right the level pill, its ring filling toward the next level,
/// and under it the "Unique words seen" counter, as the exercise lays them out. EXP arrives at the
/// level pill (`LevelPill`). The level pill opens Progress, the counter opens Your words.
private struct FeedTopBar: View {
    @Environment(AppModel.self) private var app
    @Environment(\.cardsStill) private var still
    let onTopics: () -> Void
    let onProgress: () -> Void
    let onWords: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Button(action: onTopics) {
                HStack(spacing: 6) {
                    Text(topicTitle)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                }
                .topBarPill()
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Topics: \(topicTitle)")
            .accessibilityIdentifier("topic-chip")

            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 6) {
                LevelPill(onProgress: onProgress)
                wordsSeen
            }
        }
        .padding(.horizontal, DSSpacing.screenPadding)
        .padding(.top, 4)
    }

    private var wordsSeen: some View {
        // Read on the main actor: the keyframe content below runs in a Sendable closure.
        let still = self.still
        return Button(action: onWords) {
            HStack(spacing: 6) {
                Text("Unique words seen")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(LBColor.textMuted)
                Text("\(app.wordsSeen)")
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(LBColor.text)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(LBColor.pill, in: Capsule())
        }
        .buttonStyle(PressStyle())
        .fixedSize()
        // A new word's card lands here: the pill takes it with a small bump.
        .keyframeAnimator(initialValue: 1.0, trigger: app.wordsSeen) { pill, scale in
            pill.scaleEffect(still ? 1 : scale)
        } keyframes: { _ in
            CubicKeyframe(1.16, duration: 0.12)
            SpringKeyframe(1, duration: 0.36, spring: .bouncy)
        }
        .accessibilityLabel("\(app.wordsSeen) unique words seen. Your words")
        .accessibilityIdentifier("words-seen")
    }

    private var topicTitle: String {
        app.topics.compactMap { app.library.topic($0)?.name }.joined(separator: " + ")
    }
}

private extension View {
    func topBarPill() -> some View {
        font(.system(size: 15, weight: .semibold))
            .foregroundStyle(LBColor.text)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(LBColor.pill, in: Capsule())
    }
}

/// The ring in the level pill: how far the learner is toward the next level.
struct LevelRing: View {
    let progress: Double
    /// Red for a beat as EXP lands in it.
    var lit = false

    var body: some View {
        ZStack {
            Circle().stroke(LBColor.text.opacity(0.28), lineWidth: 2.6)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(lit ? LBColor.accentText : LBColor.text, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(LBMotion.arrive, value: progress)
        }
        .frame(width: 16, height: 16)
    }
}

/// The level pill, and EXP arriving in it. A red "+10 EXP" chip slides out from behind the pill and
/// counts up, holds a beat, then slides back in; the pill takes it with a small bump, its ring
/// flashes red and fills, a few sparks fly off it and the phone ticks. A level up throws a bigger
/// burst and the level number rolls over. EXP that arrives while a chip is out adds to it, so a
/// right answer and the round's +50 read as one +70 instead of two labels on top of each other.
/// Everything happens at the pill, off the clip. Reduce Motion fades the chip in and out and
/// keeps the ring and the haptic.
private struct LevelPill: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onProgress: () -> Void
    /// The EXP the pill shows. It catches up with the learner's real EXP as the chip lands, so the
    /// ring fills when the points arrive and not before. Nil means "show the real EXP".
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
            HStack(spacing: 6) {
                LevelRing(progress: Exp.progress(for: exp), lit: lit)
                Text("Level \(Exp.level(for: exp))")
                    .contentTransition(.numericText())
            }
            .topBarPill()
        }
        .buttonStyle(PressStyle())
        .fixedSize()
        .keyframeAnimator(initialValue: 1.0, trigger: hits) { pill, scale in
            pill.scaleEffect(scale)
        } keyframes: { _ in
            CubicKeyframe(1.1, duration: 0.09)
            SpringKeyframe(1, duration: 0.4, spring: .bouncy)
        }
        .bangBurst(trigger: sparks, pieces: 6, reach: 38)
        .bangBurst(trigger: levelUps, pieces: 16, reach: 80)
        .accessibilityLabel("Level \(Exp.level(for: exp)), \(exp) EXP")
        .accessibilityIdentifier("level-pill")
        // Behind the pill, so the chip slides out from under it and back in. Outside the button's
        // own element, so VoiceOver and the UI tests can read it.
        .background(alignment: .leading) { chip }
        .onChange(of: app.expGain) { _, gain in
            guard let gain else { return }
            app.expGain = nil
            arrive(gain.amount)
        }
    }

    private var chip: some View {
        HStack(spacing: 3) {
            Text("+\(counted)")
                .font(.system(size: 14, weight: .heavy))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(counted)))
            Text("EXP")
                .font(.system(size: 11, weight: .bold))
        }
        .foregroundStyle(LBColor.onAccent)
        .padding(.horizontal, 9)
        .frame(height: 26)
        .background(LBColor.accent, in: Capsule())
        .fixedSize()
        .scaleEffect(out || reduceMotion ? 1 : 0.55, anchor: .trailing)
        .offset(x: out ? -(LevelPill.gap) : (reduceMotion ? -(LevelPill.gap) : 30))
        // The chip's right edge on the pill's left edge, then nudged out or tucked under.
        .alignmentGuide(.leading) { $0[.trailing] }
        .opacity(out ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Plus \(pending) EXP")
        .accessibilityIdentifier(out ? "exp-pop" : "exp-pop-hidden")
    }

    /// Space between the chip and the pill while it is out.
    private static let gap: CGFloat = 6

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
        // Back in under the pill, quick and accelerating, like it was swallowed.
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
                .background(LBColor.pill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .transition(.asymmetric(insertion: .scale(scale: 0.94).combined(with: .opacity), removal: .opacity))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("notice")
            }
        }
        .padding(.top, 88)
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
