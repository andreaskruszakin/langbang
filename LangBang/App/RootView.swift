import SwiftUI

/// Onboarding on first run, then the feed, Your words and Talk in the tab bar.
struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if app.hasOnboarded {
            MainView(app: app)
                .transition(.opacity)
        } else {
            OnboardingView()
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

/// Watch, Words and Talk in the system tab bar. The feed plays only while Watch is in front, and
/// hides the bar itself on the new-word card, the tests and the round end.
private struct MainTabs: View {
    @Bindable var app: AppModel
    let feed: FeedViewModel

    var body: some View {
        TabView(selection: $app.tab) {
            Tab("Watch", image: LBIcon.watch.name, value: AppModel.Tab.watch) {
                FeedView(model: feed, onWords: { app.tab = .words })
            }
            Tab("Words", image: LBIcon.saved.name, value: AppModel.Tab.words) {
                YourWordsView(app: app)
            }
            Tab("Talk", image: LBIcon.talk.name, value: AppModel.Tab.talk) {
                TalkView()
            }
        }
        // Words sits on paper, where a white tab would vanish.
        .tint(app.tab == .words ? LBColor.paperInk : .white)
        .background(LBColor.ink.ignoresSafeArea())
        .onChange(of: app.tab) { _, tab in feed.isVisible = tab == .watch }
    }
}
