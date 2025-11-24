import SwiftUI

struct LeaderboardSegmentControl: View {
    let metric: LeaderboardMetric
    let onChange: (LeaderboardMetric) -> Void
    @State private var selection: LeaderboardMetric
    @State private var previousSelectedAttributes: [NSAttributedString.Key: Any]?
    @State private var previousNormalAttributes: [NSAttributedString.Key: Any]?
    @State private var previousSelectedTintColor: UIColor?

    init(metric: LeaderboardMetric, onChange: @escaping (LeaderboardMetric) -> Void) {
        self.metric = metric
        self.onChange = onChange
        _selection = State(initialValue: metric)
    }

    var body: some View {
        Picker("", selection: $selection) {
            ForEach(LeaderboardMetric.allCases, id: \.self) { m in
                Text(m.title).tag(m)
            }
        }
        .pickerStyle(.segmented)
        .tint(.white)
        .controlSize(.large)
        .applyGlassEffectIfAvailable()
        .onChange(of: selection) { _, newValue in onChange(newValue) }
        .onChange(of: metric) { _, newValue in selection = newValue }
        .onAppear(perform: configureAppearance)
        .onDisappear(perform: restoreAppearance)
    }

    private func configureAppearance() {
        let appearance = UISegmentedControl.appearance()
        previousSelectedAttributes = appearance.titleTextAttributes(for: .selected)
        previousNormalAttributes = appearance.titleTextAttributes(for: .normal)
        previousSelectedTintColor = appearance.selectedSegmentTintColor
        appearance.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
        appearance.setTitleTextAttributes([.foregroundColor: UIColor.lightGray], for: .normal)
        appearance.selectedSegmentTintColor = UIColor(white: 1.0, alpha: 0.16)
    }

    private func restoreAppearance() {
        let appearance = UISegmentedControl.appearance()
        if let previousSelectedAttributes {
            appearance.setTitleTextAttributes(previousSelectedAttributes, for: .selected)
        } else {
            appearance.setTitleTextAttributes(nil, for: .selected)
        }
        if let previousNormalAttributes {
            appearance.setTitleTextAttributes(previousNormalAttributes, for: .normal)
        } else {
            appearance.setTitleTextAttributes(nil, for: .normal)
        }
        if let previousSelectedTintColor {
            appearance.selectedSegmentTintColor = previousSelectedTintColor
        }
    }
}

private extension View {
    @ViewBuilder
    func applyGlassEffectIfAvailable() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect()
        } else {
            self
        }
    }
}

#Preview { LeaderboardSegmentControl(metric: .streaks, onChange: { _ in }).preferredColorScheme(.dark) }
