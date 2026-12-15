import SwiftUI

/// Cards stay over the clip. Only Watch, Talk and Settings change the main view.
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
            feed = FeedViewModel(app: app, visible: app.tab == .watch && !app.options.openWords)
        }
    }
}

/// TabView keeps each page's scroll and navigation state. Place the bar outside the tab
/// controller so it never covers the study controls or the call button.
private struct MainTabs: View {
    @Bindable var app: AppModel
    let feed: FeedViewModel

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $app.tab) {
                Tab(AppModel.Tab.watch.title, image: AppModel.Tab.watch.icon.name, value: AppModel.Tab.watch) {
                    FeedView(model: feed)
                        .toolbarVisibility(.hidden, for: .tabBar)
                }
                Tab(AppModel.Tab.talk.title, image: AppModel.Tab.talk.icon.name, value: AppModel.Tab.talk) {
                    TalkView()
                        .toolbarVisibility(.hidden, for: .tabBar)
                }
                Tab(AppModel.Tab.settings.title, image: AppModel.Tab.settings.icon.name, value: AppModel.Tab.settings) {
                    NavigationStack { SettingsView() }
                        .toolbarVisibility(.hidden, for: .tabBar)
                }
            }
            .tint(.white)
            if app.tab != .watch || !feed.hidesTabBar {
                StudyBar(selection: $app.tab)
                    .padding(.horizontal, LBFeed.controlInset)
                    .frame(height: LBFeed.barHeight, alignment: .top)
                    .transition(.opacity)
            }
        }
        .background(LBColor.ink.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onChange(of: app.tab) { _, tab in feed.isVisible = tab == .watch }
    }
}

private extension AppModel.Tab {
    var title: String {
        switch self {
        case .watch: "Watch"
        case .talk: "Talk"
        case .settings: "Settings"
        }
    }

    var icon: LBIcon {
        switch self {
        case .watch: .watch
        case .talk: .talk
        case .settings: .settings
        }
    }
}

/// Only the travelling selection has ticket cuts. The full tab remains tappable.
private struct TabTicket: Shape {
    let corner: CGFloat

    func path(in rect: CGRect) -> Path {
        let face = RoundedRectangle(cornerRadius: corner, style: .continuous).path(in: rect)
        var cuts = Path()
        for x in [rect.minX, rect.maxX] {
            cuts.addEllipse(in: CGRect(x: x - 3.5, y: rect.midY - 3.5, width: 7, height: 7))
        }
        return face.subtracting(cuts)
    }
}

/// The mask carries the dark labels with the ticket, even on a jump from Watch to Talk.
private struct StudyBar: View {
    @Binding var selection: AppModel.Tab
    @Environment(\.cardsStill) private var still
    private let inset: CGFloat = 5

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
                    TabTicket(corner: LBFeed.controlCorner - inset)
                        .frame(width: width)
                        .offset(x: width * index)
                        .animation(still ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: 0.22), value: selection)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .padding(inset)
        .background(LBColor.handCard, in: LBFeed.controlShape)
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
            Text(tab.title).font(.system(size: 14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.88)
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
