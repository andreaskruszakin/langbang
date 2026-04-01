import SwiftUI

struct GrowthCurveView: View {
    let progress: CGFloat
    
    // Animation states for baseline and sparkles
    @State private var baselineProgress: CGFloat = 0
    @State private var showSparkles = false
    @State private var sparkleTrigger = 0
    
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            
            // Layout constants
            let baselineY = height * 0.90
            let curveBottomY = baselineY - 20 // Spacing between curve and baseline
            
            let startX = width * 0.01
            let endX = width * 0.95
            let curveTopY = height * 0.00
            
            ZStack(alignment: .topLeading) {
                // Animated Baseline
                Path { path in
                    path.move(to: CGPoint(x: 0, y: baselineY))
                    path.addLine(to: CGPoint(x: width, y: baselineY))
                }
                .trim(from: 0, to: baselineProgress)
                .stroke(Color.white, style: StrokeStyle(lineWidth: 1))
                
                // Exponential Curve
                GrowthCurve(startX: startX, endX: endX, bottomY: curveBottomY, topY: curveTopY)
                    .trim(from: 0, to: progress)
                    .stroke(
                        LinearGradient(
                            stops: [
                                .init(color: .white.opacity(0.4), location: 0.0),
                                .init(color: .white, location: 1.0)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
                    )
                
                // Sparkles at the end - isolated in its own layer to prevent any movement artifacts
                ZStack {
                    Image(systemName: "sparkles")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(.white)
                        .symbolEffect(.bounce, value: sparkleTrigger)
                        .opacity(showSparkles ? 1 : 0)
                        .scaleEffect(showSparkles ? 1 : 0.01)
                }
                .position(x: endX, y: curveTopY - 32)
            }
            .onAppear {
                // Animate baseline first
                withAnimation(.easeOut(duration: 0.8)) {
                    baselineProgress = 1.0
                }
            }
            .onChange(of: progress) { _, newValue in
                if newValue >= 1.0 {
                    // Show sparkles exactly after curve animation finishes (1.5s)
                    withAnimation(.bouncy(duration: 0.6).delay(1.5)) {
                        showSparkles = true
                    }
                    
                    // Trigger the bounce slightly after it appears so it's visible
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(1.5))
                        sparkleTrigger += 1
                    }
                }
            }
        }
    }
}

struct GrowthCurve: Shape {
    let startX: CGFloat
    let endX: CGFloat
    let bottomY: CGFloat
    let topY: CGFloat
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        
        let curveWidth = endX - startX
        
        // Define points
        let startPoint = CGPoint(x: startX, y: bottomY)
        let endPoint = CGPoint(x: endX, y: topY)
        
        // Control points for perfect hockey stick shape
        // CP1: Keeps the start flat and horizontal
        let control1 = CGPoint(x: startX + curveWidth * 0.6, y: bottomY)
        
        // CP2: Ensures the end goes straight to top (vertical tangent)
        // Placing it at the same X as endPoint makes the approach vertical.
        // Adjusting Y controls how "tight" the corner is.
        let control2 = CGPoint(x: endX, y: bottomY - (bottomY - topY) * 0.3)
        
        path.move(to: startPoint)
        path.addCurve(to: endPoint, control1: control1, control2: control2)
        
        return path
    }
}

#Preview {
    ZStack {
        AppBackground()
        GrowthCurveView(progress: 1.0)
            .frame(height: 280)
            .padding()
    }
}
