import SwiftUI

// Wave distortion effect for spotlight text accents.
@available(iOS 17.0, *)
private struct WaveModifier: ViewModifier {
    var length: CGFloat = 12
    var amplitude: CGFloat = 3
    var speed: CGFloat = 1.4
    
    private let startDate = Date()
    
    func body(content: Content) -> some View {
        if speed == 0 {
            effect(content: content, time: 0)
        } else {
            TimelineView(.animation) { context in
                effect(content: content, time: context.date.timeIntervalSince(startDate) * speed)
            }
        }
    }
    
    @ViewBuilder
    private func effect(content: Content, time: CGFloat) -> some View {
        content
            .padding(.vertical, amplitude)
            .drawingGroup()
            .distortionEffect(
                ShaderLibrary.wave(
                    .float(length),
                    .float(amplitude),
                    .float(time)
                ),
                maxSampleOffset: .init(width: 0, height: amplitude)
            )
    }
}

extension View {
    func wave(length: CGFloat = 24, amplitude: CGFloat = 3, speed: CGFloat = 0.8) -> some View {
        if #available(iOS 17.0, *) {
            return modifier(WaveModifier(length: length, amplitude: amplitude, speed: speed))
        } else {
            return self
        }
    }
}
