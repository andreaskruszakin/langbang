import SwiftUI

/// Onboarding on first run, then the feed, Your words and Talk in the tab bar.
struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if app.hasOnboarded {
            MainView(app: app)
                .transition(.opacity)
        } else {
            OnboardingView().preferredColorScheme(.dark)
        }
    }
}

/// Builds the feed's model once. Creating it in an initialiser would run on every redraw of the
/// root, and each throwaway model reports the first clip as viewed, inflating today's count.
private struct MainView: View {
    let app: AppModel
    @State private var feed: FeedViewModel?

    var body: some View {
        ZStack {
            LBColor.ink.ignoresSafeArea()
            if let feed { MainTabs(app: app, feed: feed) }
        }
        .onAppear {
            guard feed == nil else { return }
            feed = FeedViewModel(app: app, visible: app.tab == .watch)
        }
    }
}

/// TabView keeps each page's scroll and navigation state. Place the bar outside the tab
/// controller so it never covers the study controls or the call button.
private struct MainTabs: View {
    @Bindable var app: AppModel
    let feed: FeedViewModel
    @State private var wordsPath: [YourWordsView.Destination] = LaunchOptions.current.openSettings ? [.settings] : []

    // Settings opens from the paper collection but has the same black background as Watch.
    private var onPaper: Bool { app.tab == .words && wordsPath.isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $app.tab) {
                Tab(AppModel.Tab.watch.title, image: AppModel.Tab.watch.icon.name, value: AppModel.Tab.watch) {
                    FeedView(model: feed, onWords: { app.tab = .words })
                        .toolbarVisibility(.hidden, for: .tabBar)
                }
                Tab(AppModel.Tab.words.title, image: AppModel.Tab.words.icon.name, value: AppModel.Tab.words) {
                    YourWordsView(app: app, path: $wordsPath)
                        .toolbarVisibility(.hidden, for: .tabBar)
                }
                Tab(AppModel.Tab.talk.title, image: AppModel.Tab.talk.icon.name, value: AppModel.Tab.talk) {
                    TalkView()
                        .toolbarVisibility(.hidden, for: .tabBar)
                }
            }
            .tint(onPaper ? LBColor.paperInk : .white)
            if app.tab != .watch || !feed.hidesTabBar {
                StudyBar(selection: $app.tab)
                    .padding(.horizontal, LBFeed.controlInset)
                    .frame(height: LBFeed.barHeight, alignment: .top)
                    .transition(.opacity)
            }
        }
        .background((onPaper ? LBColor.paper : LBColor.ink).ignoresSafeArea())
        .preferredColorScheme(onPaper ? .light : .dark)
        .onChange(of: app.tab) { _, tab in feed.isVisible = tab == .watch }
    }
}

private extension AppModel.Tab {
    var title: String {
        switch self {
        case .watch: "Watch"
        case .words: "Words"
        case .talk: "Talk"
        }
    }

    var icon: LBIcon {
        switch self {
        case .watch: .watch
        case .words: .saved
        case .talk: .talk
        }
    }
}

/// The white button travels behind the labels. Masking a second ink layer with the same capsule
/// keeps the type legible while the button crosses a label, even on a jump from Watch to Talk.
private struct StudyBar: View {
    @Binding var selection: AppModel.Tab
    @Environment(\.cardsStill) private var still

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppModel.Tab.allCases, id: \.self) { item in
                tab(item)
            }
        }
        .foregroundStyle(LBColor.text.opacity(0.78))
        .overlay {
            HStack(spacing: 0) {
                ForEach(AppModel.Tab.allCases, id: \.self) { item in
                    label(item)
                }
            }
            .foregroundStyle(LBColor.onPrimary)
            .background(LBColor.primary.overlay { if !still { sweep } })
            .mask {
                GeometryReader { proxy in
                    let width = proxy.size.width / CGFloat(AppModel.Tab.allCases.count)
                    let index = CGFloat(selection.rawValue)
                    Capsule()
                        .frame(width: width)
                        .offset(x: width * index)
                        .animation(still ? nil : LBMotion.tintFill, value: selection)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .padding(5)
        .background {
            // The same punched join as the quiz, between destinations instead of answers.
            Canvas { context, size in
                let bounds = CGRect(origin: .zero, size: size)
                var track = Capsule().path(in: bounds)
                let width = (size.width - 10) / CGFloat(AppModel.Tab.allCases.count)
                for index in 1..<AppModel.Tab.allCases.count {
                    let x = 5 + CGFloat(index) * width
                    for y in [CGFloat.zero, size.height] {
                        track.addEllipse(in: CGRect(x: x - 6, y: y - 6, width: 12, height: 12))
                    }
                }
                context.clip(to: Path(bounds))
                context.fill(track, with: .color(LBColor.inkRaised), style: FillStyle(eoFill: true))
            }
        }
        .frame(maxWidth: LBFeed.controlsWidth)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
        .accessibilityIdentifier("study-bar")
    }

    private func tab(_ tab: AppModel.Tab) -> some View {
        Button {
            guard selection != tab else { return }
            Haptics.tap()
            selection = tab
        } label: { label(tab) }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityIdentifier("tab-\(tab.title.lowercased())")
        .accessibilityAddTraits(selection == tab ? .isSelected : [])
    }

    private func label(_ tab: AppModel.Tab) -> some View {
        HStack(spacing: 6) {
            tab.icon.image(18)
            Text(tab.title).font(.system(size: 14, weight: .semibold)).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 44)
        .contentShape(Rectangle())
    }

    // One glint on arrival. The resting selection is solid white.
    private var sweep: some View {
        GeometryReader { proxy in
            LinearGradient(colors: [.clear, LBFeed.blue.opacity(0.4), .white, LBFeed.red.opacity(0.34), .clear],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: 84)
                .keyframeAnimator(initialValue: CGFloat(-90), trigger: selection) { band, offset in
                    band.offset(x: offset)
                } keyframes: { _ in
                    MoveKeyframe(-90)
                    LinearKeyframe(proxy.size.width + 90, duration: 0.42)
                }
        }
    }
}
