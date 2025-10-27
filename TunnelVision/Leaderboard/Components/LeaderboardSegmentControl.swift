import SwiftUI

struct LeaderboardSegmentControl: View {
    let metric: LeaderboardMetric
    let onChange: (LeaderboardMetric) -> Void
    @State private var selection: LeaderboardMetric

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
        .controlSize(.large)
        .applyGlassEffectIfAvailable()
        .onChange(of: selection) { onChange($0) }
        .onChange(of: metric) { selection = $0 }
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
