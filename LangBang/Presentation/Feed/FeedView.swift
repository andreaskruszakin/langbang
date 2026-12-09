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
/// and under it the "Unique words seen" counter, as the exercise lays them out. "+10 EXP" pops
/// beside the level pill and fades. The level pill opens Progress, the counter opens Your words.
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

            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 6) {
                level
                wordsSeen
            }
        }
        .animation(LBMotion.arrive, value: app.exp)
        .padding(.horizontal, DSSpacing.screenPadding)
        .padding(.top, 4)
    }

    private var level: some View {
        Button(action: onProgress) {
            HStack(spacing: 6) {
                LevelRing(progress: app.expProgress)
                Text("Level \(app.expLevel)")
                    .contentTransition(.numericText())
            }
            .topBarPill()
        }
        .buttonStyle(PressStyle())
        .fixedSize()
        .accessibilityLabel("Level \(app.expLevel), \(app.exp) EXP")
        .accessibilityIdentifier("level-pill")
        // Outside the button's own element, so VoiceOver and the UI tests can read the pop.
        .overlay(alignment: .leading) {
            ExpPop().alignmentGuide(.leading) { $0[.trailing] + 8 }
        }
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

    var body: some View {
        ZStack {
            Circle().stroke(LBColor.text.opacity(0.28), lineWidth: 2.6)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(LBColor.text, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(LBMotion.arrive, value: progress)
        }
        .frame(width: 16, height: 16)
    }
}

/// "+10 EXP" beside the level pill: rises a little and fades over about a second.
private struct ExpPop: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: AppModel.ExpGain?
    @State private var risen = false

    var body: some View {
        ZStack {
            if let shown {
                Text("+\(shown.amount) EXP")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(LBColor.accentText)
                    .fixedSize()
                    .offset(y: risen || reduceMotion ? 0 : 6)
                    .transition(.opacity)
                    .id(shown.id)
                    .accessibilityIdentifier("exp-pop")
            }
        }
        .allowsHitTesting(false)
        .onChange(of: app.expGain) { _, gain in
            guard let gain else { return }
            risen = false
            withAnimation(LBMotion.pop) { shown = gain; risen = true }
            app.expGain = nil
            Task {
                try? await Task.sleep(for: .seconds(1.1))
                guard shown?.id == gain.id else { return }
                withAnimation(LBMotion.leave) { shown = nil }
            }
        }
    }
}

/// One short line over the feed, such as "Too fast. That one didn't count."
private struct NoticeView: View {
    let model: FeedViewModel
    @State private var shown: String?

    var body: some View {
        ZStack {
            if let shown {
                Text(shown)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(LBColor.text)
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .background(LBColor.pill, in: Capsule())
                    .transition(.asymmetric(insertion: .scale(scale: 0.94).combined(with: .opacity), removal: .opacity))
                    .accessibilityIdentifier("notice")
            }
        }
        .padding(.top, 88)
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
        .onChange(of: model.notice) { _, notice in
            guard let notice else { return }
            withAnimation(LBMotion.pop) { shown = notice }
            model.notice = nil
            Task {
                try? await Task.sleep(for: .seconds(1.6))
                withAnimation(LBMotion.leave) { shown = nil }
            }
        }
    }
}
