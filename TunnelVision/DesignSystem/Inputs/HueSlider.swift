import SwiftUI

/// A custom hue slider with a rainbow gradient track and circular thumb.
///
/// Usage:
/// ```swift
/// HueSlider(hue: $hue)
/// ```
public struct HueSlider: View {
    @Binding public var hue: Double
    
    private let trackHeight: CGFloat = 36
    private let thumbSize: CGFloat = 28
    
    public init(hue: Binding<Double>) {
        self._hue = hue
    }
    
    public var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Rainbow gradient track
                LinearGradient(
                    colors: [
                        Color(hue: 0.0, saturation: 1.0, brightness: 1.0),
                        Color(hue: 0.15, saturation: 1.0, brightness: 1.0),
                        Color(hue: 0.33, saturation: 1.0, brightness: 1.0),
                        Color(hue: 0.5, saturation: 1.0, brightness: 1.0),
                        Color(hue: 0.66, saturation: 1.0, brightness: 1.0),
                        Color(hue: 0.83, saturation: 1.0, brightness: 1.0),
                        Color(hue: 1.0, saturation: 1.0, brightness: 1.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: trackHeight)
                .clipShape(Capsule())
                
                // Thumb
                Circle()
                    .fill(Color(hue: hue, saturation: 1.0, brightness: 1.0))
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
                        updateHue(from: value.location.x, width: geometry.size.width)
                    }
            )
        }
        .frame(height: trackHeight)
    }
    
    private func thumbPosition(in width: CGFloat) -> CGFloat {
        let usableWidth = width - thumbSize
        return hue * usableWidth
    }
    
    private func updateHue(from x: CGFloat, width: CGFloat) {
        let usableWidth = width - thumbSize
        let clampedX = max(0, min(x - thumbSize / 2, usableWidth))
        hue = clampedX / usableWidth
    }
}

// MARK: - Preview

#Preview("Hue Slider") {
    struct PreviewWrapper: View {
        @State private var hue: Double = 0.33
        
        var body: some View {
            VStack(spacing: 24) {
                HueSlider(hue: $hue)
                    .padding(.horizontal, 16)
                
                Text("Hue: \(hue, format: .number.precision(.fractionLength(2)))")
                    .foregroundStyle(.white)
                
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(hue: hue, saturation: 1.0, brightness: 1.0))
                    .frame(height: 60)
                    .padding(.horizontal, 16)
            }
            .padding(.vertical, 24)
            .background(Color.black)
        }
    }
    
    return PreviewWrapper()
}
