import SwiftUI

/// Animates text word-by-word with fade, blur, and slide-up effect.
/// Each word starts faint, blurred, and slightly below, then animates to full opacity, sharpness, and position.
struct WordFadeInView: View {
    let fullText: String
    let wordDelay: Double
    let startDelay: Double
    
    @State private var visibleWordCount: Int = 0
    @State private var offsetWordCount: Int = 0
    @State private var hasStarted = false
    
    private var words: [String] {
        fullText.split(separator: " ").map(String.init)
    }
    
    init(
        _ text: String,
        wordDelay: Double = 0.035,
        startDelay: Double = 0
    ) {
        self.fullText = text
        self.wordDelay = wordDelay
        self.startDelay = startDelay
    }
    
    var body: some View {
        // Use plain text for layout, overlay animated words on top
        ZStack {
            // Invisible text for stable layout
            buildStableText()
                .opacity(0)
            
            // Animated overlay
            FlowLayout(spacing: 4) {
                ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                    let isVisible = index < visibleWordCount
                    let isPositioned = index < offsetWordCount
                    
                    Text(word)
                        .opacity(isVisible ? 1.0 : 0.0)
                        .blur(radius: isVisible ? 0.0 : 8.0)
                        .offset(y: isPositioned ? 0 : 12)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .foregroundColor(.white)
        .font(.largeTitle.weight(.bold))
        .multilineTextAlignment(.center)
        .onAppear {
            guard !hasStarted else { return }
            hasStarted = true
            startAnimation()
        }
    }
    
    private func buildStableText() -> Text {
        words.enumerated().reduce(Text("")) { result, item in
            let (index, word) = item
            let separator = index < words.count - 1 ? " " : ""
            return result + Text(word + separator)
        }
    }
    
    private func startAnimation() {
        for i in 1...words.count {
            let delay = startDelay + Double(i) * wordDelay
            
            // Fade and blur animation (faster)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(.easeInOut(duration: 0.8)) {
                    visibleWordCount = i
                }
            }
            
            // Offset animation (slower)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(.easeInOut(duration: 0.9)) {
                    offsetWordCount = i
                }
            }
        }
    }
}

// MARK: - Flow Layout for wrapping text

struct FlowLayout: Layout {
    var spacing: CGFloat = 4
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = FlowResult(
            in: proposal.replacingUnspecifiedDimensions().width,
            subviews: subviews,
            spacing: spacing
        )
        return result.size
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let maxWidth = bounds.width
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        
        var lineStartIndex = 0
        
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(.unspecified)
            
            if x + size.width > maxWidth && x > 0 {
                // Place previous line centered
                placeLine(subviews: subviews, range: lineStartIndex..<index, bounds: bounds, y: y, totalWidth: x - spacing)
                
                // New line
                x = 0
                y += lineHeight + spacing
                lineHeight = 0
                lineStartIndex = index
            }
            
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        
        // Place the last line
        if lineStartIndex < subviews.count {
            placeLine(subviews: subviews, range: lineStartIndex..<subviews.count, bounds: bounds, y: y, totalWidth: x - spacing)
        }
    }
    
    private func placeLine(subviews: Subviews, range: Range<Int>, bounds: CGRect, y: CGFloat, totalWidth: CGFloat) {
        let startX = bounds.minX + (bounds.width - max(0, totalWidth)) / 2
        var currentX = startX
        
        for index in range {
            let subview = subviews[index]
            let size = subview.sizeThatFits(.unspecified)
            
            // Align vertically to top of the line (or could do center of line height if needed)
            subview.place(at: CGPoint(x: currentX, y: bounds.minY + y), proposal: .unspecified)
            
            currentX += size.width + spacing
        }
    }
    
    struct FlowResult {
        var size: CGSize = .zero
        var positions: [CGPoint] = []
        
        init(in maxWidth: CGFloat, subviews: Subviews, spacing: CGFloat) {
            var x: CGFloat = 0
            var y: CGFloat = 0
            var lineHeight: CGFloat = 0
            
            for subview in subviews {
                let size = subview.sizeThatFits(.unspecified)
                
                if x + size.width > maxWidth && x > 0 {
                    // Move to next line
                    x = 0
                    y += lineHeight + spacing
                    lineHeight = 0
                }
                
                positions.append(CGPoint(x: x, y: y))
                lineHeight = max(lineHeight, size.height)
                x += size.width + spacing
            }
            
            self.size = CGSize(width: maxWidth, height: y + lineHeight)
        }
    }
}

// MARK: - Staggered Multi-Line Version

/// Coordinates multiple lines with staggered word animations.
struct StaggeredTextView: View {
    let lines: [String]
    let wordDelay: Double
    let lineDelay: Double
    
    init(
        _ lines: [String],
        wordDelay: Double = 0.035,
        lineDelay: Double = 0.04
    ) {
        self.lines = lines
        self.wordDelay = wordDelay
        self.lineDelay = lineDelay
    }
    
    var body: some View {
        VStack(alignment: .center, spacing: 4) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                let previousWordCount = lines.prefix(index)
                    .reduce(0) { $0 + $1.split(separator: " ").count }
                let startDelay = Double(previousWordCount) * wordDelay + Double(index) * lineDelay
                
                WordFadeInView(line, wordDelay: wordDelay, startDelay: startDelay)
            }
        }
    }
}

// MARK: - Preview

#Preview("Word Fade - Single Line") {
    ZStack {
        Color.black.ignoresSafeArea()
        
        StaggeredTextView([
            "Even a tiny daily progress compounds and turns into a massive change over time"
        ])
        .padding()
    }
}

#Preview("Word Fade - Multi Line") {
    ZStack {
        Color.black.ignoresSafeArea()
        
        StaggeredTextView([
            "Even a tiny daily",
            "progress compounds",
            "and turns into a massive",
            "change over time"
        ])
        .padding()
    }
}
