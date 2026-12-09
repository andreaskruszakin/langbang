import SwiftUI

/// Onboarding on first run, then the feed. There is no tab bar: Your words opens from the words
/// seen pill and holds Talk and Settings.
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
    @State private var showWords = LaunchOptions.current.openWords

    var body: some View {
        ZStack {
            LBColor.ink.ignoresSafeArea()
            if let feed { FeedView(model: feed, onWords: { showWords = true }) }
        }
        .onAppear {
            guard feed == nil else { return }
            feed = FeedViewModel(app: app)
            feed?.isVisible = !showWords
        }
        .fullScreenCover(isPresented: $showWords) {
            YourWordsView()
        }
        .onChange(of: showWords) { _, shown in feed?.isVisible = !shown }
    }
}
