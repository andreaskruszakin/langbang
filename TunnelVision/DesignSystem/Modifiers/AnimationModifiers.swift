import SwiftUI

/// Centralized animation presets for TunnelVision
public enum DSAnimation {
    /// Fast animation (0.2s)
    public static let fast = Animation.easeInOut(duration: 0.2)
    
    /// Medium animation (0.4s)
    public static let medium = Animation.easeInOut(duration: 0.4)
    
    /// Slow animation (0.6s)
    public static let slow = Animation.easeInOut(duration: 0.6)
    
    /// Spring animation for cards/carousel
    public static let spring = Animation.spring(response: 0.6, dampingFraction: 0.8)
    
    /// Snappy spring for quick interactions
    public static let snappySpring = Animation.spring(response: 0.4, dampingFraction: 0.8)
    
    /// Bouncy spring for playful elements
    public static let bouncySpring = Animation.spring(response: 0.5, dampingFraction: 0.6)
}

// MARK: - Animated Appear Modifier

/// A modifier that animates view appearance with scale and opacity.
public struct AnimatedAppearModifier: ViewModifier {
    @State private var isVisible = false
    public var delay: Double = 0
    
    public func body(content: Content) -> some View {
        content
            .scaleEffect(isVisible ? 1 : 0.8)
            .opacity(isVisible ? 1 : 0)
            .onAppear {
                withAnimation(DSAnimation.spring.delay(delay)) {
                    isVisible = true
                }
            }
    }
}

/// A modifier that animates view with a slide-up effect.
public struct SlideUpModifier: ViewModifier {
    @State private var isVisible = false
    public var delay: Double = 0
    public var offset: CGFloat = 20
    
    public func body(content: Content) -> some View {
        content
            .offset(y: isVisible ? 0 : offset)
            .opacity(isVisible ? 1 : 0)
            .onAppear {
                withAnimation(DSAnimation.medium.delay(delay)) {
                    isVisible = true
                }
            }
    }
}

// MARK: - View Extensions

public extension View {
    /// Animates the view appearance with scale and fade.
    func animatedAppear(delay: Double = 0) -> some View {
        modifier(AnimatedAppearModifier(delay: delay))
    }
    
    /// Animates the view with a slide-up effect.
    func slideUp(delay: Double = 0, offset: CGFloat = 20) -> some View {
        modifier(SlideUpModifier(delay: delay, offset: offset))
    }
    
    /// Applies a press feedback animation (scale down on press).
    func pressEffect(scale: CGFloat = 0.95) -> some View {
        self.buttonStyle(PressEffectButtonStyle(scale: scale))
    }
}

// MARK: - Press Effect Button Style

/// Button style that scales down on press for tactile feedback.
public struct PressEffectButtonStyle: ButtonStyle {
    public var scale: CGFloat = 0.95
    
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(DSAnimation.fast, value: configuration.isPressed)
    }
}

// MARK: - Preview

#Preview("Animation Modifiers") {
    ZStack {
        AppBackground()
        
        VStack(spacing: 24) {
            Text("Animated Appear")
                .padding()
                .frame(maxWidth: .infinity)
                .cardStyle()
                .animatedAppear()
            
            Text("Slide Up (0.2s delay)")
                .padding()
                .frame(maxWidth: .infinity)
                .cardStyle()
                .slideUp(delay: 0.2)
            
            Button("Press Effect") {}
                .padding()
                .frame(maxWidth: .infinity)
                .cardStyle()
                .pressEffect()
        }
        .foregroundStyle(.white)
        .padding()
    }
}
