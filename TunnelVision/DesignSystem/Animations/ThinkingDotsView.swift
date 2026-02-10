import SwiftUI

/// Three pulsing dots that indicate AI is generating a response.
struct ThinkingDotsView: View {
    let color: Color

    @State private var isAnimating = false

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                    .opacity(isAnimating ? 1.0 : 0.3)
                    .scaleEffect(isAnimating ? 1.2 : 0.85)
                    .animation(
                        .easeInOut(duration: 0.5)
                            .repeatForever(autoreverses: true)
                            .delay(Double(index) * 0.15),
                        value: isAnimating
                    )
            }
        }
        .padding(.vertical, 8)
        .onAppear {
            isAnimating = true
        }
    }
}
