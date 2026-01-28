import SwiftUI

struct PremiumBadge: View {
    var body: some View {
        ZStack {
            // 1. Base Content (Layout Driver) with Background
            HStack(spacing: 3) {
                Image(systemName: "bolt.fill")
                    .font(.system(.caption, weight: .bold))
                Text("Get PRO")
                    .font(.system(.caption, weight: .bold))
            }
            .foregroundStyle(.black)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                ZStack {
                    // Gradient Background
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.85, green: 0.88, blue: 0.98), // Light Periwinkle
                                    Color(red: 0.65, green: 0.92, blue: 0.98)  // Light Cyan
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    
                    // Border Shimmer
                    Capsule()
                        .strokeBorder(.white, lineWidth: 1.5)
                        .shimmer(speed: 3.5, delay: 2.5, isolated: true)
                }
            )
            .overlay(
                // 2. Text Shimmer (Isolated White)
                HStack(spacing: 3) {
                    Image(systemName: "bolt.fill")
                        .font(.system(.caption, weight: .bold))
                    Text("Get PRO")
                        .font(.system(.caption, weight: .bold))
                }
                .foregroundStyle(.white) // White shine
                .shimmer(speed: 4.5, delay: 4.5, isolated: true)
            )
        }
        .fixedSize()
    }
}

#Preview {
    ZStack {
        AppBackground()
        PremiumBadge()
    }
}
