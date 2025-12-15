import SwiftUI

/// Apple Pay style slide-to-confirm button with expanding fill and shimmer text.
struct SlideToEvolveView: View {
    @Binding var progress: CGFloat
    var onComplete: () -> Void
    
    // Configuration
    var config = Config()
    
    struct Config {
        var idleText: String = "Slide to Evolve"
        var onSwipeText: String = "Step into flow"
        var confirmationText: String = "Confirmed"
        var tint: Color = .green
        var foregroundColor: Color = .white
        var height: CGFloat = 60
    }
    
    @State private var offsetX: CGFloat = 0
    @State private var isCompleted = false
    @State private var animateShimmer = true
    @State private var lastMilestone: Int = -1
    
    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let knobSize = size.height
            let maxLimit = size.width - knobSize
            let progressValue = maxLimit == 0 ? 0 : offsetX / maxLimit
            let extraCapsuleWidth = (size.width - knobSize) * progressValue
            
            ZStack(alignment: .leading) {
                // Background track
                Capsule()
                    .fill(Color(white: 0.15))
                    .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 0)
                
                // Tint fill (expands with progress)
                Capsule()
                    .fill(config.tint)
                    .frame(width: knobSize + extraCapsuleWidth, height: knobSize)
                
                // Text layers
                leadingTextView(size, progressValue: progressValue)
                
                HStack(spacing: 0) {
                    knobView(size, progress: progressValue, maxLimit: maxLimit)
                        .zIndex(1)
                    
                    shimmerTextView(size, progressValue: progressValue)
                }
            }
            .frame(height: config.height)
            .containerRelativeFrame(.horizontal) { value, _ in
                let ratio: CGFloat = 0.8
                return value * ratio
            }
            .allowsHitTesting(!isCompleted)
            .frame(maxWidth: 300)
        }
        .frame(height: config.height)
    }
    
    // MARK: - Knob View
    
    private func knobView(_ size: CGSize, progress: CGFloat, maxLimit: CGFloat) -> some View {
        let knobSize = size.height
        
        return Circle()
            .fill(Color.black.opacity(0.85))
            .frame(width: knobSize, height: knobSize)
            .overlay {
                Circle()
                    .stroke(config.tint)
            }
            .overlay {
                ZStack {
                    Image(systemName: "chevron.right")
                        .opacity(1 - progress)
                        .blur(radius: progress * 10)
                    
                    Image(systemName: "checkmark")
                        .opacity(progress)
                        .blur(radius: (1 - progress) * 10)
                }
                .font(SwiftUI.Font.title3.bold())
            }
            .shadow(color: .black.opacity(0.25), radius: 6, x: 0, y: 3)
            .contentShape(.circle)
            .scaleEffect(isCompleted ? 0.6 : 1, anchor: .center)
            .offset(x: isCompleted ? maxLimit : offsetX)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        offsetX = min(max(value.translation.width, 0), maxLimit)
                        self.progress = offsetX / maxLimit
                        provideMilestoneHaptic(for: self.progress)
                    }
                    .onEnded { _ in
                        if offsetX >= maxLimit {
                            // Complete
                            animateShimmer = false
                            withAnimation(.smooth) {
                                isCompleted = true
                            }
                            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                            onComplete()
                        } else {
                            // Spring back
                            withAnimation(.smooth) {
                                offsetX = 0
                                self.progress = 0
                            }
                        }
                    }
            )
    }
    
    // MARK: - Shimmer Text View (Idle)
    
    private func shimmerTextView(_ size: CGSize, progressValue: CGFloat) -> some View {
        let styledText = Text(config.idleText)
            .font(.subheadline.bold())
            .foregroundColor(config.foregroundColor.opacity(0.7))
        
        return styledText
            .frame(maxWidth: .infinity)
            .shimmer(animateShimmer)
            .opacity(Double(1.0 - progressValue * 2.0))
            .blur(radius: progressValue * 10.0)
    }
    
    // MARK: - Leading Text View (Revealed)
    
    private func leadingTextView(_ size: CGSize, progressValue: CGFloat) -> some View {
        let swipeText = Text(config.onSwipeText)
            .font(.subheadline.bold())
            .foregroundColor(config.foregroundColor)
        
        let confirmText = Text(config.confirmationText)
            .font(.subheadline.bold())
            .foregroundColor(config.foregroundColor)
        
        return ZStack {
            swipeText
                .opacity(isCompleted ? 0 : 1)
                .blur(radius: isCompleted ? 10 : 0)
            
            confirmText
                .opacity(!isCompleted ? 0 : 1)
                .blur(radius: !isCompleted ? 10 : 0)
        }
        .frame(maxWidth: .infinity)
        .padding(.trailing, size.height / 2)
        .mask {
            Rectangle()
                .scale(x: progressValue, anchor: .leading)
        }
    }
    
    // MARK: - Haptic Feedback
    
    private func provideMilestoneHaptic(for progress: CGFloat) {
        let milestone = Int(progress * 4)
        if milestone > lastMilestone {
            lastMilestone = milestone
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
}

// MARK: - Shimmer Effect

extension View {
    @ViewBuilder
    func shimmer(_ animate: Bool) -> some View {
        if animate {
            self
                .overlay {
                    GeometryReader { geometry in
                        let size = geometry.size
                        
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        .clear,
                                        .white.opacity(0.5),
                                        .clear
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: size.width * 0.5)
                            .offset(x: -size.width)
                            .modifier(ShimmerAnimation())
                    }
                }
                .mask(self)
        } else {
            self
        }
    }
}

struct ShimmerAnimation: ViewModifier {
    @State private var offsetX: CGFloat = 0
    
    func body(content: Content) -> some View {
        content
            .offset(x: offsetX)
            .onAppear {
                withAnimation(.linear(duration: 2).repeatForever(autoreverses: false)) {
                    offsetX = UIScreen.main.bounds.width * 2
                }
            }
    }
}

// MARK: - Preview

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        
        VStack {
            Spacer()
            SlideToEvolveView(progress: .constant(0)) {}
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
        }
    }
    .preferredColorScheme(.dark)
}
