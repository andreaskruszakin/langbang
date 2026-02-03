import SwiftUI

/// A custom saturation/brightness slider with a dynamic gradient based on the current hue.
///
/// Usage:
/// ```swift
/// SaturationSlider(saturation: $saturation, hue: hue)
/// ```
public struct SaturationSlider: View {
    @Binding public var saturation: Double
    public let hue: Double
    
    private let trackHeight: CGFloat = 36
    private let thumbSize: CGFloat = 28
    
    public init(saturation: Binding<Double>, hue: Double) {
        self._saturation = saturation
        self.hue = hue
    }
    
    public var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Dynamic gradient from desaturated to fully saturated
                LinearGradient(
                    colors: [
                        Color(hue: hue, saturation: 0.2, brightness: 1.0),
                        Color(hue: hue, saturation: 1.0, brightness: 1.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: trackHeight)
                .clipShape(Capsule())
                
                // Thumb
                Circle()
                    .fill(Color(hue: hue, saturation: saturation, brightness: 1.0))
                    .frame(width: thumbSize, height: thumbSize)
                    .overlay(
                        Circle()
                            .stroke(Color.white, lineWidth: 3)
                    )
                    .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                    .offset(x: thumbPosition(in: geometry.size.width))
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        updateSaturation(from: value.location.x, width: geometry.size.width)
                    }
            )
        }
        .frame(height: trackHeight)
    }
    
    private func thumbPosition(in width: CGFloat) -> CGFloat {
        let usableWidth = width - thumbSize
        return saturation * usableWidth
    }
    
    private func updateSaturation(from x: CGFloat, width: CGFloat) {
        let usableWidth = width - thumbSize
        let clampedX = max(0, min(x - thumbSize / 2, usableWidth))
        saturation = clampedX / usableWidth
    }
}

// MARK: - Preview

#Preview("Saturation Slider") {
    struct PreviewWrapper: View {
        @State private var saturation: Double = 0.5
        @State private var hue: Double = 0.33
        
        var body: some View {
            VStack(spacing: 24) {
                HueSlider(hue: $hue)
                    .padding(.horizontal, 16)
                
                SaturationSlider(saturation: $saturation, hue: hue)
                    .padding(.horizontal, 16)
                
                Text("Saturation: \(saturation, format: .number.precision(.fractionLength(2)))")
                    .foregroundStyle(.white)
                
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(hue: hue, saturation: saturation, brightness: 1.0))
                    .frame(height: 60)
                    .padding(.horizontal, 16)
            }
            .padding(.vertical, 24)
            .background(Color.black)
        }
    }
    
    return PreviewWrapper()
}
