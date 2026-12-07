import SwiftUI
import RiveRuntime

/// Compact streak badge showing flame icon + streak count for toolbar display.
/// Tappable to show streak detail sheet.
struct StreakBadge: View {
    let count: Int
    @Binding var showStreakDetail: Bool
    
    /// The golden yellow color used for streak display
    private let streakColor = DSColors.streakGold
    
    /// Rive model for the flame, kept as a state object so the `.riv` file is parsed once per
    /// badge and not again every time the toolbar re-renders. We keep a handle to stop it.
    @StateObject private var flame = RiveViewModel(fileName: "flame_animationff")
    
    /// Linear gradient requested: rgba(251, 194, 84, 1) -> rgba(255, 234, 133, 1)
    private var streakGradient: LinearGradient {
        LinearGradient(
            colors: [
                DSColors.streakAmber,
                DSColors.streakCream
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
    
    init(count: Int, showStreakDetail: Binding<Bool> = .constant(false)) {
        self.count = count
        self._showStreakDetail = showStreakDetail
    }

    var body: some View {
        Button(action: { showStreakDetail = true }) {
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
        .buttonStyle(.plain)
        .accessibilityLabel("\(count) day streak")
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 20) {
            StreakBadge(count: 7)
            StreakBadge(count: 76)
            StreakBadge(count: 365)
        }
    }
    .preferredColorScheme(.dark)
}
