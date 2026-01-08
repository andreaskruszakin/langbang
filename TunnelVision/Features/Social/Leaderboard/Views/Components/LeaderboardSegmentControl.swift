import SwiftUI

struct LeaderboardSegmentControl: View {
    let metric: LeaderboardMetric
    let onChange: (LeaderboardMetric) -> Void

    var body: some View {
        LeaderboardSegmentedControlRepresentable(
            metric: metric,
            onChange: onChange
        )
        .frame(height: 44)
    }
}

/// UIKit-backed segmented control for full styling control
private struct LeaderboardSegmentedControlRepresentable: UIViewRepresentable {
    let metric: LeaderboardMetric
    let onChange: (LeaderboardMetric) -> Void

    func makeUIView(context: Context) -> UISegmentedControl {
        let control = UISegmentedControl(items: LeaderboardMetric.allCases.map { $0.title })
        control.selectedSegmentIndex = LeaderboardMetric.allCases.firstIndex(of: metric) ?? 0
        
        // Style the control
        control.backgroundColor = UIColor(white: 1.0, alpha: 0.08)
        control.selectedSegmentTintColor = UIColor(white: 1.0, alpha: 0.16)
        
        // White text for selected, light gray for normal
        control.setTitleTextAttributes([
            .foregroundColor: UIColor.white,
            .font: UIFont.systemFont(ofSize: 15, weight: .medium)
        ], for: .selected)
        control.setTitleTextAttributes([
            .foregroundColor: UIColor.lightGray,
            .font: UIFont.systemFont(ofSize: 15, weight: .medium)
        ], for: .normal)
        
        control.addTarget(context.coordinator, action: #selector(Coordinator.valueChanged(_:)), for: .valueChanged)
        
        return control
    }

    func updateUIView(_ uiView: UISegmentedControl, context: Context) {
        let index = LeaderboardMetric.allCases.firstIndex(of: metric) ?? 0
        if uiView.selectedSegmentIndex != index {
            uiView.selectedSegmentIndex = index
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onChange: onChange)
    }

    class Coordinator: NSObject {
        let onChange: (LeaderboardMetric) -> Void

        init(onChange: @escaping (LeaderboardMetric) -> Void) {
            self.onChange = onChange
        }

        @objc func valueChanged(_ sender: UISegmentedControl) {
            let allCases = LeaderboardMetric.allCases
            guard sender.selectedSegmentIndex < allCases.count else { return }
            onChange(allCases[sender.selectedSegmentIndex])
        }
    }
}

#Preview { LeaderboardSegmentControl(metric: .streaks, onChange: { _ in }).preferredColorScheme(.dark) }
