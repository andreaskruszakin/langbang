import SwiftUI

/// A row showing two vision summaries side-by-side with progress bars.
/// Replaces feature-specific VisionSummaryRow.
public struct VisionSummaryRow: View {
    public let left: VisionSummary?
    public let right: VisionSummary?
    
    public init(left: VisionSummary?, right: VisionSummary?) {
        self.left = left
        self.right = right
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                // Move the title inside the rounded rectangle at the top
                Text("Visions")
                    .font(.system(.headline, weight: .semibold))
                    .foregroundStyle(.white)

                HStack(spacing: 12) {
                    visionCell(left)
                    StyledDivider()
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

    private func visionCell(_ v: VisionSummary?) -> some View {
        HStack(spacing: 12) {
            Text(v?.emoji ?? "")
                .font(.system(.title3, weight: .medium))
            VStack(alignment: .leading, spacing: 8) {
                Text(v?.title ?? "")
                    .font(.system(.footnote, weight: .medium))
                    .foregroundStyle(.white)
                ProgressBar(progress: v?.progressRatio ?? 0)
                Text(v?.progressText ?? "0/0 habits")
                    .font(.system(.caption2))
                    .foregroundStyle(.white.opacity(0.8))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
    }

    private struct ProgressBar: View {
        let progress: Double

        var clampedProgress: Double {
            min(max(progress, 0), 1)
        }

        var body: some View {
            GeometryReader { geo in
                let width = geo.size.width * clampedProgress
                Capsule()
                    .fill(Color.white.opacity(0.15))
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(LinearGradient(colors: [Color.yellow, Color.orange], startPoint: .leading, endPoint: .trailing))
                            .frame(width: width)
                            .opacity(clampedProgress > 0 ? 1 : 0.6)
                    }
            }
            .frame(height: 6)
        }
    }
}

#Preview {
    let a = VisionSummary(id: UUID(), title: "Founder mode", emoji: "👨🏼‍🚀", completed: 4, total: 5)
    let b = VisionSummary(id: UUID(), title: "Peak physique", emoji: "🥷🏻", completed: 5, total: 5)
    return ZStack { AppBackground();
        VisionSummaryRow(left: a, right: b).padding()
    }.preferredColorScheme(.dark)
}
