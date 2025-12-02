import SwiftUI

/// Thin progress strip displayed at the bottom of timer habit cards.
/// Uses native SwiftUI ProgressView for proper clipping and animation.
struct HabitRowNowProgressStrip: View {
    let progress: CGFloat
    
    private let stripHeight: CGFloat = 1
    
    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ProgressView(value: max(0, min(1, progress)))
                .progressViewStyle(StripProgressStyle())
                .frame(height: stripHeight)
        }
    }
}

// MARK: - Custom Progress Style
/// Custom progress style matching the cyan/blue gradient design.
private struct StripProgressStyle: ProgressViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        GeometryReader { geo in
            let fraction = configuration.fractionCompleted ?? 0
            let height = max(geo.size.height, 1)
            let radius = height / 2
            
            ZStack(alignment: .leading) {
                // Background track
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color.white.opacity(0.15))
                
                // Progress fill - custom light blue
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                .white,
                                Color(red: 0.6, green: 0.83, blue: 0.96)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: fraction * geo.size.width)
                    .animation(.interactiveSpring(response: 0.35, dampingFraction: 0.85), value: fraction)
            }
            // Ensure both background and fill are clipped to the same rounded shape
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 20) {
            // 25% progress
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.gray.opacity(0.15))
                HabitRowNowProgressStrip(progress: 0.25)
            }
            .frame(height: 80)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            
            // 60% progress
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                HabitRowNowProgressStrip(progress: 0.6)
            }
            .frame(height: 80)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            
            // 100% progress
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.gray.opacity(0.15))
                HabitRowNowProgressStrip(progress: 1.0)
            }
            .frame(height: 80)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}
