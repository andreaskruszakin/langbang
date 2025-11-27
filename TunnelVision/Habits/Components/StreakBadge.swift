import SwiftUI
import RiveRuntime

/// Compact streak badge showing flame icon + streak count for toolbar display.
struct StreakBadge: View {
    let count: Int
    
    /// The golden yellow color used for streak display
    private let streakColor = Color(red: 1.0, green: 0.84, blue: 0.0)
    
    /// Rive model for the flame. We keep a handle so we can stop any animations.
    private let flame = RiveViewModel(fileName: "flame_animationff")
    
    /// Linear gradient requested: rgba(251, 194, 84, 1) -> rgba(255, 234, 133, 1)
    private var streakGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 1, green: 0.72, blue: 0.26),
                Color(red: 1, green: 0.91, blue: 0.52)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var body: some View {
        HStack(spacing: 4) {
            // Static flame from Rive (first frame only)
            flame.view()
                .frame(width: 24, height: 24)
                .allowsHitTesting(false)
                .onAppear {
                    // Force-stop any animations that may exist in the Rive file
                    flame.stop()
                }
            
            Text("\(count)")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(streakGradient)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        VStack(spacing: 20) {
            StreakBadge(count: 7)
            StreakBadge(count: 76)
            StreakBadge(count: 365)
        }
    }
    .preferredColorScheme(.dark)
}
