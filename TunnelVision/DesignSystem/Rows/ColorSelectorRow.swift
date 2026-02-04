import SwiftUI

/// Preset colors for the color selector
public enum ColorPreset: CaseIterable, Identifiable {
    case noColor
    case green
    case white
    case purple
    case pink
    case blue
    case red
    case orange
    case yellow
    case cyan
    case mint
    
    public var id: Self { self }
    
    public var color: Color {
        switch self {
        case .noColor: return .clear
        case .green: return Color(hue: 0.38, saturation: 0.85, brightness: 0.85)
        case .white: return .white
        case .purple: return Color(hue: 0.72, saturation: 0.55, brightness: 0.75)
        case .pink: return Color(hue: 0.95, saturation: 0.55, brightness: 0.85)
        case .blue: return Color(hue: 0.58, saturation: 0.90, brightness: 1.0)
        case .red: return Color(hue: 0.0, saturation: 0.75, brightness: 0.9)
        case .orange: return Color(hue: 0.08, saturation: 0.85, brightness: 1.0)
        case .yellow: return Color(hue: 0.15, saturation: 0.80, brightness: 1.0)
        case .cyan: return Color(hue: 0.52, saturation: 0.70, brightness: 0.95)
        case .mint: return Color(hue: 0.45, saturation: 0.50, brightness: 0.90)
        }
    }
}

/// A color selector row with preset colors and expandable hue/saturation sliders.
/// Follows the same expand/collapse pattern as ReminderEditorView.
///
/// Usage:
/// ```swift
/// ColorSelectorRow(selectedColor: $color)
/// ```
public struct ColorSelectorRow: View {
    @Binding public var selectedColor: Color
    
    @State private var isExpanded: Bool = false
    @State private var hue: Double = 0.33
    @State private var saturation: Double = 1.0
    @State private var isCustomColor: Bool = false
    
    private let circleSize: CGFloat = 44
    private let spacing: CGFloat = 12
    
    public init(selectedColor: Binding<Color>) {
        self._selectedColor = selectedColor
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Color circles row with edge fade
            ZStack {
                ScrollView(.horizontal) {
                    HStack(spacing: spacing) {
                        // Rainbow picker button
                        rainbowButton
                        
                        // Divider
                        Rectangle()
                            .fill(Color.gray.opacity(0.4))
                            .frame(width: 2, height: 32)
                            .clipShape(RoundedRectangle(cornerRadius: .infinity, style: .continuous))
                        
                        // Preset colors
                        ForEach(ColorPreset.allCases) { preset in
                            presetCircle(for: preset)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4) // Extra space for stroke
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
                .padding(.vertical, 12)
                
                // Edge fade gradients - with bottom fade for smooth transition
                HStack(spacing: 0) {
                    // Left fade - blur with gradient mask (fades right and bottom)
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .frame(width: 24)
                        .mask(
                            // Combine horizontal and vertical fade
                            LinearGradient(
                                colors: [.white, .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .mask(
                                LinearGradient(
                                    stops: [
                                        .init(color: .white, location: 0),
                                        .init(color: .white, location: 0.7),
                                        .init(color: .clear, location: 1)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        )
                        .allowsHitTesting(false)
                    
                    Spacer()
                    
                    // Right fade - blur with gradient mask (fades left and bottom)
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .frame(width: 24)
                        .mask(
                            LinearGradient(
                                colors: [.clear, .white],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .mask(
                                LinearGradient(
                                    stops: [
                                        .init(color: .white, location: 0),
                                        .init(color: .white, location: 0.7),
                                        .init(color: .clear, location: 1)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        )
                        .allowsHitTesting(false)
                }
            }
            
            // Expanded sliders - animate in/out with opacity only
            if isExpanded {
                slidersSection
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .background(Color.clear.glassTint())
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .animation(.easeInOut(duration: 0.25), value: isExpanded)
        .onChange(of: hue) { _, _ in
            if isCustomColor {
                updateColorFromSliders()
            }
        }
        .onChange(of: saturation) { _, _ in
            if isCustomColor {
                updateColorFromSliders()
            }
        }
    }
    
    // MARK: - Sliders Section
    
    private var slidersSection: some View {
        VStack(spacing: 12) {
            HueSlider(hue: $hue)
            SaturationSlider(saturation: $saturation, hue: hue)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
    }
    
    // MARK: - Rainbow Button
    
    private var rainbowButton: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.25)) {
                isExpanded.toggle()
                if isExpanded {
                    isCustomColor = true
                    updateColorFromSliders()
                }
            }
        } label: {
            ZStack {
                // Rainbow gradient circle with blur
                Circle()
                    .fill(
                        AngularGradient(
                            colors: [
                                Color(hue: 0.0, saturation: 1.0, brightness: 1.0),
                                Color(hue: 0.15, saturation: 1.0, brightness: 1.0),
                                Color(hue: 0.33, saturation: 1.0, brightness: 1.0),
                                Color(hue: 0.5, saturation: 1.0, brightness: 1.0),
                                Color(hue: 0.66, saturation: 1.0, brightness: 1.0),
                                Color(hue: 0.83, saturation: 1.0, brightness: 1.0),
                                Color(hue: 1.0, saturation: 1.0, brightness: 1.0)
                            ],
                            center: .center
                        )
                    )
                    .frame(width: circleSize, height: circleSize)
                    .blur(radius: 3)
                    .clipShape(Circle())
                
                // Center dot when expanded (shows current color)
                if isExpanded {
                    Circle()
                        .fill(Color(hue: hue, saturation: saturation, brightness: 1.0))
                        .frame(width: 20, height: 20)
                        .overlay(
                            Circle()
                                .stroke(Color.white, lineWidth: 2)
                        )
                }
            }
            .overlay(
                Circle()
                    .stroke(isCustomColor ? Color.white : Color.clear, lineWidth: 3)
            )
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Preset Circle
    
    private func presetCircle(for preset: ColorPreset) -> some View {
        let isSelected: Bool
        if preset == .noColor {
            isSelected = !isCustomColor && isNoColorSelected(selectedColor)
        } else {
            isSelected = !isCustomColor && colorsMatch(selectedColor, preset.color)
        }
        
        return Button {
            isCustomColor = false
            withAnimation(.easeInOut(duration: 0.25)) {
                isExpanded = false
            }
            selectedColor = preset.color
        } label: {
            if preset == .noColor {
                noColorCircle(isSelected: isSelected)
            } else {
                Circle()
                    .fill(preset.color)
                    .frame(width: circleSize, height: circleSize)
                    .overlay(
                        Circle()
                            .stroke(isSelected ? (preset == .white ? Color.black : Color.white) : Color.clear, lineWidth: 3)
                    )
            }
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Helpers
    
    private func updateColorFromSliders() {
        selectedColor = Color(hue: hue, saturation: saturation, brightness: 1.0)
    }

    private func noColorCircle(isSelected: Bool) -> some View {
        ZStack {
            Circle()
                .fill(Color.clear)
                .frame(width: circleSize, height: circleSize)
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.6), lineWidth: 2)
                )

            Rectangle()
                .fill(Color.white.opacity(0.8))
                .frame(width: 2, height: circleSize * 0.75)
                .rotationEffect(.degrees(45))
        }
        .overlay(
            Circle()
                .stroke(isSelected ? Color.white : Color.clear, lineWidth: 3)
        )
    }

    private func isNoColorSelected(_ color: Color) -> Bool {
        let uiColor = UIColor(color)
        return uiColor.cgColor.alpha <= 0.01
    }
    
    private func colorsMatch(_ color1: Color, _ color2: Color) -> Bool {
        // Simple comparison - in production you'd want a more robust solution
        let uiColor1 = UIColor(color1)
        let uiColor2 = UIColor(color2)
        
        var h1: CGFloat = 0, s1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var h2: CGFloat = 0, s2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        
        uiColor1.getHue(&h1, saturation: &s1, brightness: &b1, alpha: &a1)
        uiColor2.getHue(&h2, saturation: &s2, brightness: &b2, alpha: &a2)
        
        let tolerance: CGFloat = 0.05
        return abs(h1 - h2) < tolerance && abs(s1 - s2) < tolerance && abs(b1 - b2) < tolerance
    }
}

// MARK: - Preview

#Preview("Color Selector Row") {
    struct PreviewWrapper: View {
        @State private var color: Color = .green
        
        var body: some View {
            VStack(spacing: 24) {
                ColorSelectorRow(selectedColor: $color)
                
                RoundedRectangle(cornerRadius: 16)
                    .fill(color)
                    .frame(height: 80)
                    .overlay(
                        Text("Selected Color")
                            .foregroundStyle(color == .white ? .black : .white)
                    )
            }
            .padding(16)
            .background(DSColors.surfaceElevated.ignoresSafeArea())
        }
    }
    
    return PreviewWrapper()
        .preferredColorScheme(.dark)
}

#Preview("Color Selector - Expanded") {
    struct PreviewWrapper: View {
        @State private var color: Color = Color(hue: 0.33, saturation: 0.8, brightness: 1.0)
        
        var body: some View {
            VStack(spacing: 24) {
                ColorSelectorRow(selectedColor: $color)
                
                RoundedRectangle(cornerRadius: 16)
                    .fill(color)
                    .frame(height: 80)
            }
            .padding(16)
            .background(DSColors.surfaceElevated.ignoresSafeArea())
        }
    }
    
    return PreviewWrapper()
        .preferredColorScheme(.dark)
}
