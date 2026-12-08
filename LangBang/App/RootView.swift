import SwiftUI

/// Topic picker on first run, then the feed and the Saved list in TunnelVision's native tab bar.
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
        .onAppear { if feed == nil { feed = FeedViewModel(app: app) } }
    }
}

private struct MainTabs: View {
    @Bindable var app: AppModel
    let feed: FeedViewModel

    var body: some View {
        GeometryReader { proxy in
            TabView(selection: $app.tab) {
                Tab("Watch", systemImage: "play.rectangle.fill", value: AppModel.Tab.watch) {
                    FeedView(model: feed)
                }
                Tab("Saved", systemImage: "bookmark.fill", value: AppModel.Tab.saved) {
                    SavedView()
                }
                .badge(app.saved.count)
                Tab("Talk", systemImage: "waveform", value: AppModel.Tab.talk) {
                    TalkView()
                }
            }
            .tint(.white)
            .overlay { FlyingWord(size: proxy.size) }
        }
        .background(LBColor.ink.ignoresSafeArea())
        .onChange(of: app.tab, initial: true) { _, tab in feed.isVisible = tab == .watch }
    }
}

/// A saved word flies from the card into the Saved tab.
private struct FlyingWord: View {
    @Environment(AppModel.self) private var app
    let size: CGSize
    @State private var word: String?
    @State private var landed = false

    var body: some View {
        ZStack {
            if let word {
                Text(word)
                    .font(LBFont.japanese(24, weight: .bold))
                    .foregroundStyle(LBColor.onAccent)
                    .padding(.horizontal, 16)
                    .frame(height: 46)
                    .background(LBColor.accent, in: Capsule())
                    .scaleEffect(landed ? 0.3 : 1)
                    .opacity(landed ? 0 : 1)
                    .position(landed ? CGPoint(x: size.width * 0.62, y: size.height - 4)
                                     : CGPoint(x: size.width / 2, y: size.height * 0.62))
            }
        }
        .allowsHitTesting(false)
        .onChange(of: app.flyingWord) { _, new in
            guard let new else { return }
            Task {
                // Let the card's confirmation land and the card close first.
                try? await Task.sleep(for: .milliseconds(700))
                landed = false
                word = new
                try? await Task.sleep(for: .milliseconds(40))
                withAnimation(LBMotion.fly) { landed = true }
                try? await Task.sleep(for: .milliseconds(450))
                word = nil
                app.flyingWord = nil
            }
        }
    }
}
