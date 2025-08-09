import SwiftUI

// This file is part of the Vision Creation flow.
// It allows users to select which days of the week they want to perform their action.
// It uses the shared VisionCreationState to maintain state across the flow.
// Note: This file requires VisionCreationState.swift to be in the same module.

struct DaySelectorView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var state: VisionCreationState
    
    // Callback when user completes day selection
    var onComplete: () -> Void
    
    // Day mapping - Sunday is 0 in iOS but we want Monday first
    private let daysOfWeek = ["M", "T", "W", "T", "F", "S", "S"]
    private let dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    
    // Action SF Symbol mapping - in a real app this would be more robust
    private var actionSymbol: String {
        switch state.action.lowercased() {
        case _ where state.action.contains("run"):
            return "figure.run"
        case _ where state.action.contains("workout"):
            return "dumbbell"
        case _ where state.action.contains("meditate"):
            return "peacesign"
        case _ where state.action.contains("read"):
            return "book.fill"
        case _ where state.action.contains("content"):
            return "video.fill"
        case _ where state.action.contains("meal"):
            return "fork.knife"
        case _ where state.action.contains("cold"):
            return "snowflake"
        case _ where state.action.contains("plunge"):
            return "drop.fill"
        case _ where state.action.contains("pray"):
            return "hands.sparkles"
        case _ where state.action.contains("business"):
            return "briefcase.fill"
        default:
            return "figure.dance"
        }
    }
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header with back button and title
                HStack {
                    Button(action: {
                        dismiss()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title2)
                            .foregroundColor(.white)
                    }
                    
                    Spacer()
                    
                    Text("NEW VISION")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
                .padding(.horizontal)
                .padding(.top, 16)
                .padding(.bottom, 40)
                
                Spacer()
                
                // Instruction text with SF Symbol and action
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center, spacing: 4) {
                        Text("Tap the days you want to")
                            .font(.system(size: 32, weight: .semibold))
                            .foregroundColor(Color.gray.opacity(0.8))
                    }
                    
                    HStack(alignment: .center, spacing: 8) {
                        Image(systemName: actionSymbol)
                            .font(.title)
                            .foregroundColor(.white)
                        
                        Text(state.action + ".")
                            .font(.system(size: 32, weight: .semibold))
                            .foregroundColor(.white)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 16)
                
                // Day selector
                VStack(spacing: 20) {
                    // Day labels at the top
                    HStack(spacing: 12) {
                        ForEach(0..<7, id: \.self) { index in
                            Text(daysOfWeek[index])
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(state.selectedDays.contains(index) ? .white : Color.gray.opacity(0.6))
                                .frame(width: 40)
                        }
                    }
                    .padding(.horizontal)
                    
                    // Day selector buttons (empty boxes)
                    HStack(spacing: 12) {
                        ForEach(0..<7, id: \.self) { index in
                            Button(action: {
                                toggleDay(index)
                            }) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(state.selectedDays.contains(index) ? Color.white : Color.gray.opacity(0.4))
                                    .frame(width: 40, height: 40)
                            }
                        }
                    }
                    .padding(.horizontal)
                }
                .padding(.bottom, 60)
                
                Spacer()
                
                // Helper text
                VStack {
                    Text("Start simple. You can also edit this later.")
                        .foregroundColor(Color.gray.opacity(0.8))
                        .font(.system(size: 18, weight: .semibold))
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 24)
                        .padding(.horizontal)
                }
                .frame(maxWidth: .infinity)
                .background(Color.gray.opacity(0.2))
                .cornerRadius(16)
                .padding(.horizontal)
                .padding(.bottom, 40)
                
                // Continue button
                Button(action: {
                    // Update the state to include day names and show reminder setup
                    state.showReminderSetup = true
                    // Don't call onComplete here - let ReminderSetupView handle completion
                }) {
                    Text("Continue")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .cornerRadius(12)
                }
                .padding(.horizontal)
                .padding(.bottom, 50)
            }
        }
        .fullScreenCover(isPresented: $state.showReminderSetup) {
            ReminderSetupView(state: state, onComplete: onComplete)
        }
    }
    
    // Toggle the selection state of a day
    private func toggleDay(_ day: Int) {
        if state.selectedDays.contains(day) {
            // Remove the day if it's already selected
            if let index = state.selectedDays.firstIndex(of: day) {
                state.selectedDays.remove(at: index)
            }
        } else {
            // Add the day if it's not selected
            state.selectedDays.append(day)
        }
    }
}

#Preview {
    DaySelectorView(
        state: VisionCreationState(),
        onComplete: {}
    )
}
