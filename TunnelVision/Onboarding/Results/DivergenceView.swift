import SwiftUI

/// Compound growth visualization screen showing 1% daily → 37.78x yearly potential.
struct DivergenceView: View {
    var onComplete: () -> Void
    
    @State private var progress: CGFloat = 0
    @State private var showCTA = false
    
    // MARK: - Computed Values
    
    /// Daily habit percentage (0% → 1%)
    private var dailyHabit: Double {
        progress * 1.0
    }
    
    /// Yearly multiplier using compound formula: (1 + daily)^365
    private var yearlyMultiplier: Double {
        pow(1.0 + (dailyHabit / 100), 365)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerSection
                .padding(.top, 60)
            
            Spacer()
            
            // Compound growth chart
            chartSection
                .padding(.horizontal, 24)
            
            Spacer()
            
            // Stats section
            statsSection
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            
            // Slider
            SlideToEvolveView(progress: $progress) {
                withAnimation(.easeInOut(duration: 0.5)) {
                    showCTA = true
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, showCTA ? 16 : 40)
            
            // CTA Button
            if showCTA {
                ctaButton
                    .padding(.horizontal, 24)
                    .padding(.bottom, 40)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showCTA)
    }
    
    // MARK: - Header
    
    private var headerSection: some View {
        VStack(spacing: 8) {
            Text("The Divergence")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(.white)
            
            Text("Based on your potential.")
                .font(.body)
                .foregroundStyle(.gray)
        }
    }
    
    // MARK: - Chart
    
    private var chartSection: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            
            ZStack {
                // Baseline (flat dashed line)
                Path { path in
                    path.move(to: CGPoint(x: 0, y: height * 0.85))
                    path.addLine(to: CGPoint(x: width, y: height * 0.85))
                }
                .stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .foregroundStyle(.white.opacity(0.3))
                
                // "EXISTING (1.00x)" label
                Text("EXISTING (1.00x)")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.gray)
                    .position(x: 60, y: height * 0.85 + 20)
                
                // Exponential curve
                ExponentialCurve(progress: progress)
                    .stroke(
                        LinearGradient(
                            colors: [.purple.opacity(0.6), .white],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round)
                    )
                    .shadow(color: .white.opacity(0.5), radius: 8)
                
                // Growth label (appears near end)
                if progress > 0.7 {
                    growthLabel
                        .position(x: width - 50, y: height * 0.15)
                        .opacity(Double((progress - 0.7) / 0.3))
                }
            }
        }
        .frame(height: 250)
    }
    
    private var growthLabel: some View {
        Text("\(Int(yearlyMultiplier))x Growth")
            .font(.caption.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(.ultraThinMaterial)
                    .environment(\.colorScheme, .dark)
            )
    }
    
    // MARK: - Stats
    
    private var statsSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("DAILY HABIT")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.gray)
                
                Text(String(format: "%.1f%%", dailyHabit))
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(.white)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Text("YEARLY RESULT")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.gray)
                
                Text(String(format: "%.2fx", yearlyMultiplier))
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
    }
    
    // MARK: - CTA Button
    
    @ViewBuilder
    private var ctaButton: some View {
        if #available(iOS 26.0, *) {
            Button(action: onComplete) {
                Text("Step into flow")
                    .font(.headline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.glassProminent)
            .tint(.white)
        } else {
            Button(action: onComplete) {
                Text("Step into flow")
                    .font(.headline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .foregroundStyle(.black)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white)
                    )
            }
            .buttonStyle(.plain)
            .clipShape(Capsule(style: .continuous))
        }
    }
}

// MARK: - Exponential Curve Shape

/// Custom shape that draws an exponential growth curve based on progress.
struct ExponentialCurve: Shape {
    var progress: CGFloat
    
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        
        let baselineY = rect.height * 0.85
        let maxHeight = rect.height * 0.1
        
        // Number of points to draw based on progress
        let pointCount = Int(progress * 100)
        guard pointCount > 1 else {
            // Just draw starting point
            path.move(to: CGPoint(x: 0, y: baselineY))
            return path
        }
        
        path.move(to: CGPoint(x: 0, y: baselineY))
        
        for i in 1...pointCount {
            let x = (CGFloat(i) / 100) * rect.width
            // Exponential: y = baselineY - (exponential growth scaled)
            let t = CGFloat(i) / 100
            let exponentialValue = pow(37.78, t) // 1 → 37.78
            let normalizedY = (exponentialValue - 1) / (37.78 - 1) // 0 → 1
            let y = baselineY - (normalizedY * (baselineY - maxHeight))
            
            path.addLine(to: CGPoint(x: x, y: y))
        }
        
        return path
    }
}

// MARK: - Preview

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        DivergenceView {}
    }
    .preferredColorScheme(.dark)
}
