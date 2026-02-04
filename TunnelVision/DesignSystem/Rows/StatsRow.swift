import SwiftUI

/// A reusable row showing two statistics separated by a divider, with optional tooltips.
/// Replaces feature-specific HabitStatsRow.
public struct StatsRow: View {
    public let leftValue: Int
    public let leftLabel: String
    public let leftIcon: String
    public let leftTooltip: (title: String, description: String)?
    
    public let rightValue: Int
    public let rightLabel: String
    public let rightIcon: String
    public let rightTooltip: (title: String, description: String)?
    
    @State private var showLeftTooltip = false
    @State private var showRightTooltip = false
    
    /// Displayed values - animate from these to target values
    @State private var displayedLeft: Int = 0
    @State private var displayedRight: Int = 0
    @State private var hasInitialized = false
    
    public init(
        leftValue: Int,
        leftLabel: String,
        leftIcon: String,
        leftTooltip: (title: String, description: String)? = nil,
        rightValue: Int,
        rightLabel: String,
        rightIcon: String,
        rightTooltip: (title: String, description: String)? = nil
    ) {
        self.leftValue = leftValue
        self.leftLabel = leftLabel
        self.leftIcon = leftIcon
        self.leftTooltip = leftTooltip
        self.rightValue = rightValue
        self.rightLabel = rightLabel
        self.rightIcon = rightIcon
        self.rightTooltip = rightTooltip
    }
    
    public var body: some View {
        HStack(spacing: 0) {
            statColumn(
                value: displayedLeft,
                label: leftLabel,
                icon: leftIcon,
                showTooltip: $showLeftTooltip,
                tooltip: leftTooltip
            )
            
            Divider()
                .overlay(Color.white.opacity(0.15))
                .frame(height: 48)
            
            statColumn(
                value: displayedRight,
                label: rightLabel,
                icon: rightIcon,
                showTooltip: $showRightTooltip,
                tooltip: rightTooltip
            )
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(white: 0.12),
                            Color(white: 0.09),
                            Color(white: 0.07)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onAppear {
            initializeValues()
        }
        .onChange(of: leftValue) { _, newValue in
            updateLeft(to: newValue)
        }
        .onChange(of: rightValue) { _, newValue in
            updateRight(to: newValue)
        }
    }
    
    /// Initialize values - either instantly (cached) or with animation
    private func initializeValues() {
        guard !hasInitialized else { return }
        hasInitialized = true
        
        // If values are already available (cached), set instantly
        if leftValue != 0 || rightValue != 0 {
            displayedLeft = leftValue
            displayedRight = rightValue
        }
    }
    
    /// Animate left value changes with counting effect
    private func updateLeft(to newValue: Int) {
        guard hasInitialized else {
            displayedLeft = newValue
            return
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            displayedLeft = newValue
        }
    }
    
    /// Animate right value changes with counting effect
    private func updateRight(to newValue: Int) {
        guard hasInitialized else {
            displayedRight = newValue
            return
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            displayedRight = newValue
        }
    }
    
    @ViewBuilder
    private func statColumn(
        value: Int,
        label: String,
        icon: String,
        showTooltip: Binding<Bool>,
        tooltip: (title: String, description: String)?
    ) -> some View {
        Button {
            if tooltip != nil {
                showTooltip.wrappedValue = true
            }
        } label: {
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    Text("\(value)")
                        .font(.system(size: 24, weight: .bold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: value)
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundStyle(.white)
                
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.gray)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: showTooltip, arrowEdge: .bottom) {
            if let tooltip = tooltip {
                tooltipContent(
                    icon: icon,
                    title: tooltip.title,
                    description: tooltip.description
                )
            }
        }
    }
    
    private func tooltipContent(icon: String, title: String, description: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                
                Spacer()
            }
            
            Text(description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(width: 280)
        .presentationCompactAdaptation(.popover)
    }
}

#Preview {
    ZStack {
        AppBackground()
        StatsRow(
            leftValue: 14,
            leftLabel: "Momentum",
            leftIcon: "bolt.fill",
            leftTooltip: (title: "What is Momentum", description: "Momentum reflects how consistently you return to this habit."),
            rightValue: 20,
            rightLabel: "Completions",
            rightIcon: "sparkle"
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}
