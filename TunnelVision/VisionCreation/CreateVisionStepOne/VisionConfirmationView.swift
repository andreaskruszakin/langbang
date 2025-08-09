import SwiftUI

// This file is part of the Vision Creation flow.
// It shows users a confirmation of their selected identity and action.
// It uses the shared VisionCreationState to maintain state across the flow.
// Note: This file requires VisionCreationState.swift to be in the same module.

struct VisionConfirmationView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var state: VisionCreationState
    
    // Callback when the user completes the vision process
    var onComplete: (() -> Void)? = nil
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header with title and close button
                HStack {
                    Text("NEW VISION")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    Button(action: {
                        dismiss()
                    }) {
                        Image(systemName: "xmark")
                            .font(.title2)
                            .foregroundColor(.white)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 16)
                
                Spacer()
                
                // Vision statement - Natural flowing sentence layout
                FlexibleSentenceView.readonly(
                    identity: state.identity,
                    action: state.action
                )
                .padding(.horizontal)
                
                Spacer()
                
                // Caption box
                VStack {
                    Text("That's your vision. ")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white) +
                    Text("Take a second to see if it feels true to you.")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(Color.gray.opacity(0.8))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .padding(.horizontal)
                .background(Color.gray.opacity(0.2))
                .cornerRadius(16)
                .padding(.horizontal)
                .padding(.bottom, 40)
                
                // Continue button
                Button(action: {
                    state.showDaySelector = true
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
        .fullScreenCover(isPresented: $state.showDaySelector) {
            DaySelectorView(
                state: state,
                onComplete: onComplete ?? {}
            )
        }
    }
}

#Preview {
    VisionConfirmationView(
        state: VisionCreationState(),
        onComplete: {}
    )
}
