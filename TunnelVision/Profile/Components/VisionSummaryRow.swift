import SwiftUI

struct VisionSummaryRow: View {
    let left: ProfileViewModel.VisionSummary?
    let right: ProfileViewModel.VisionSummary?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                // Move the title inside the rounded rectangle at the top
                Text("Visions")
                    .font(.system(.headline, weight: .semibold))
                    .foregroundColor(.white)

                HStack(spacing: 12) {
                    visionCell(left)
                    Divider().background(Color.white.opacity(0.2))
                    visionCell(right)
                }
            }
            .padding(12) // inset content from the stroke
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.white.opacity(0.2))
            )
        }
    }

    private func visionCell(_ v: ProfileViewModel.VisionSummary?) -> some View {
        HStack(spacing: 12) {
            Text(v?.emoji ?? "")
                .font(.system(.title3, weight: .medium))
            VStack(alignment: .leading, spacing: 6) {
                Text(v?.title ?? "")
                    .font(.system(.footnote, weight: .medium))
                    .foregroundColor(.white)
                if let progressText = v?.progressText, let pct = Self.parseProgress(progressText) {
                    Gauge(value: pct, in: 0...1) {
                        EmptyView()
                    }
                    .gaugeStyle(.accessoryLinearCapacity)
                    .tint(Gradient(colors: [Color.yellow, Color.orange]))
                    .frame(height: 4)
                } else {
                    Gauge(value: 0, in: 0...1) { EmptyView() }
                        .gaugeStyle(.accessoryLinearCapacity)
                        .tint(Gradient(colors: [Color.yellow, Color.orange]))
                        .frame(height: 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
    }

    private static func parseProgress(_ s: String) -> Double? {
        // Parses formats like "4/5 habits" into 0.8
        let comps = s.split(separator: " ").first?.split(separator: "/") ?? []
        guard comps.count == 2,
              let done = Double(comps[0]),
              let total = Double(comps[1]), total > 0
        else { return nil }
        return min(max(done / total, 0), 1)
    }
}

#Preview {
    let a = ProfileViewModel.VisionSummary(id: UUID(), title: "Founder mode", emoji: "👨🏼‍🚀", progressText: "4/5 habits")
    let b = ProfileViewModel.VisionSummary(id: UUID(), title: "Peak physique", emoji: "🥷🏻", progressText: "5/5 habits")
    return ZStack { Color.black.ignoresSafeArea();
        VisionSummaryRow(left: a, right: b).padding()
    }.preferredColorScheme(.dark)
}
