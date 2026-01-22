import SwiftUI

// MARK: - TakeBreakSheet

/// Sheet for selecting break duration with a wheel picker.
/// Allows user to select 1-15 minutes for a break from their habit.
struct TakeBreakSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    /// Selected break duration in minutes (1-15)
    @State private var selectedMinutes: Int = 5
    
    private enum CountdownState: Equatable {
        case counting(Int)
        case finalizing(Int)
        case ready
    }
    
    /// Countdown before Select button becomes active
    @State private var countdownState: CountdownState = .counting(7)
    
    /// Timer for countdown
    @State private var countdownTimer: Timer?
    
    /// Callback when user confirms break duration
    let onSelect: (Int) -> Void
    
    /// Available break durations (1-15 minutes)
    private let availableMinutes = Array(1...15)
    
    /// Whether the Select button is enabled
    private var isSelectEnabled: Bool {
        if case .ready = countdownState { return true }
        return false
    }
    
    var body: some View {
        VStack(spacing: 8) {
            // Title
            Text("Take a break for...")
                .font(.title2)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 24)
            
            Text("Pauses app blocking. Your timer keeps running.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.6))
                .frame(maxWidth: .infinity, alignment: .leading)
            
            // Wheel Picker with fixed "min" label
            ZStack {
                // The wheel picker (just numbers)
                Picker("Minutes", selection: $selectedMinutes) {
                    ForEach(availableMinutes, id: \.self) { minutes in
                        Text("\(minutes)")
                            .tag(minutes)
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 180)
                
                // Fixed "min" label in the center-right
                Text("min")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .offset(x: 40)
            }
            
            Spacer()
            
            // Select Button (with countdown)
            selectButton
                .padding(.bottom, 24)
        }
        .padding(.horizontal, 24)
        .background(Color(red: 0.10588, green: 0.10588, blue: 0.1106))
        .presentationDetents([.height(400)])
        .presentationDragIndicator(.visible)
        .onAppear { startCountdown() }
        .onDisappear { stopCountdown() }
    }
    
    // MARK: - Countdown
    
    private func startCountdown() {
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            switch countdownState {
            case .counting(let seconds):
                if seconds > 1 {
                    countdownState = .counting(seconds - 1)
                } else {
                    countdownState = .finalizing(1)
                }
            case .finalizing(let seconds):
                if seconds > 1 {
                    countdownState = .finalizing(seconds - 1)
                } else {
                    countdownState = .ready
                    stopCountdown()
                }
            case .ready:
                stopCountdown()
            }
        }
    }
    
    private func stopCountdown() {
        countdownTimer?.invalidate()
        countdownTimer = nil
    }
    
    // MARK: - Select Button
    
    private let totalCountdown: Double = 7.0
    
    @ViewBuilder
    private var selectButton: some View {
        Button(action: confirmSelection) {
            ZStack {
                Capsule()
                    .fill(isSelectEnabled ? Color.white : Color.gray.opacity(0.3))
                
                if !isSelectEnabled {
                    GeometryReader { geo in
                        let progress = countdownProgress
                        Capsule()
                            .fill(Color.gray.opacity(0.45))
                            .frame(width: geo.size.width * progress)
                            .animation(.linear(duration: 1.0), value: countdownState)
                    }
                }
                
                // Button text
                Text(buttonTitle)
                    .font(.title3)
                    .fontWeight(.medium)
                    .foregroundStyle(isSelectEnabled ? .black : .white.opacity(0.7))
            }
            .frame(height: 56)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isSelectEnabled)
    }
    
    // MARK: - Actions
    
    private func confirmSelection() {
        guard isSelectEnabled else { return }
        onSelect(selectedMinutes)
        dismiss()
    }

    private var countdownProgress: Double {
        switch countdownState {
        case .counting(let seconds):
            return min(1, max(0, 1.0 - (Double(seconds) / totalCountdown)))
        case .finalizing:
            return 1.0
        case .ready:
            return 1.0
        }
    }

    private var buttonTitle: String {
        switch countdownState {
        case .counting(let seconds):
            return "Wait for \(seconds)s"
        case .finalizing:
            return "Wait one sec more"
        case .ready:
            return "Select"
        }
    }
}

// MARK: - Preview

#Preview {
    Color.black
        .sheet(isPresented: .constant(true)) {
            TakeBreakSheet { minutes in
                print("Selected \(minutes) minutes")
            }
        }
        .preferredColorScheme(.dark)
}
