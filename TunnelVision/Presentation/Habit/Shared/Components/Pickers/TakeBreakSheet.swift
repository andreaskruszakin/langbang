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
        SheetContainer(
            backgroundColor: DSColors.surfaceSecondary,
            horizontalPadding: 24
        ) {
            SheetHeader(
                title: "Take a break for...",
                subtitle: "Pauses app blocking. Your timer keeps running.",
                titleFont: .title2.weight(.semibold),
                topPadding: 24
            )
            .padding(.bottom, 8)
            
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
        ActionButton(
            title: buttonTitle,
            style: .primary,
            isDisabled: !isSelectEnabled
        ) {
            confirmSelection()
        }
        .overlay(alignment: .leading) {
            if !isSelectEnabled {
                GeometryReader { geo in
                    Rectangle()
                        .fill(Color.gray.opacity(0.15))
                        .frame(width: geo.size.width * countdownProgress)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .mask(Capsule())
                        .animation(.linear(duration: 1.0), value: countdownState)
                }
                .allowsHitTesting(false)
            }
        }
        .clipShape(Capsule())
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
