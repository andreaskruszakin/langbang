import SwiftUI

/// A single card showing Momentum and Completions separated by a divider
struct HabitStatsRow: View {
    let momentum: Int
    let completions: Int
    
    @State private var showCompletionsTooltip = false
    @State private var showMomentumTooltip = false
    
    /// Displayed values - animate from these to target values
    @State private var displayedMomentum: Int = 0
    @State private var displayedCompletions: Int = 0
    @State private var hasInitialized = false
    
    var body: some View {
        HStack(spacing: 0) {
            statColumn(
                value: displayedMomentum,
                label: "Momentum",
                icon: "bolt.fill",
                showTooltip: $showMomentumTooltip
            )
            .popover(isPresented: $showMomentumTooltip, arrowEdge: .bottom) {
                tooltipContent(
                    icon: "bolt.fill",
                    title: "What is Momentum",
                    description: "Momentum reflects how consistently you return to this habit. It rises when you practice and only decreases after a day of inactivity."
                )
            }
            
            Divider()
                .overlay(Color.white.opacity(0.15))
                .frame(height: 48)
            
            statColumn(
                value: displayedCompletions,
                label: "Completions",
                icon: "sparkle",
                showTooltip: $showCompletionsTooltip
            )
            .popover(isPresented: $showCompletionsTooltip, arrowEdge: .bottom) {
                tooltipContent(
                    icon: "sparkle",
                    title: "What are Completions",
                    description: "Completions show how many times you've done this habit in total. It's a simple count of every time you showed up."
                )
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onAppear {
            initializeValues()
        }
        .onChange(of: momentum) { _, newValue in
            updateMomentum(to: newValue)
        }
        .onChange(of: completions) { _, newValue in
            updateCompletions(to: newValue)
        }
    }
    
    /// Initialize values - either instantly (cached) or with animation
    private func initializeValues() {
        guard !hasInitialized else { return }
        hasInitialized = true
        
        // If values are already available (cached), set instantly
        if momentum != 0 || completions != 0 {
            displayedMomentum = momentum
            displayedCompletions = completions
        }
    }
    
    /// Animate momentum changes with counting effect
    private func updateMomentum(to newValue: Int) {
        guard hasInitialized else {
            displayedMomentum = newValue
            return
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            displayedMomentum = newValue
        }
    }
    
    /// Animate completions changes with counting effect
    private func updateCompletions(to newValue: Int) {
        guard hasInitialized else {
            displayedCompletions = newValue
            return
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            displayedCompletions = newValue
        }
    }
    
    private func statColumn(
        value: Int,
        label: String,
        icon: String,
        showTooltip: Binding<Bool>
    ) -> some View {
        Button {
            showTooltip.wrappedValue = true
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
        Color.black.ignoresSafeArea()
        HabitStatsRow(momentum: 14, completions: 20)
            .padding()
    }
    .preferredColorScheme(.dark)
}
