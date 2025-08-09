import SwiftUI

struct VisionIdentityView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var state = VisionCreationState()
    
    // Callback when the entire flow completes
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
                
                // Main content - Natural flowing sentence layout
                FlexibleSentenceView(
                    identity: state.identity,
                    action: state.action,
                    onIdentityTap: { state.showIdentitySelection = true },
                    onActionTap: { state.showActionSelection = true }
                )
                .padding(.horizontal)
                
                Spacer()
                
                // Guidance text box
                VStack {
                    Text("Your actions follow your identity. Choose who you want to be, and let your actions follow.")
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
                
                // CTA Button - Always enabled with smart navigation
                Button(action: {
                    handleDefineVisionTap()
                }) {
                    Text("Define your vision")
                        .font(.headline)
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .cornerRadius(12)
                        .padding(.horizontal)
                }
                .padding(.bottom, 50)
            }
        }
        .onTapGesture {
            hideKeyboard()
        }
        .fullScreenCover(isPresented: $state.showIdentitySelection) {
            IdentitySelectionView(state: state)
        }
        .fullScreenCover(isPresented: $state.showActionSelection) {
            ActionSelectionView(state: state)
        }
        .fullScreenCover(isPresented: $state.showConfirmation) {
            VisionConfirmationView(
                state: state,
                onComplete: onComplete
            )
        }
    }
    
    private func hideKeyboard() {
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
    
    private func handleDefineVisionTap() {
        // Smart navigation: guide user to next step based on what's missing
        if state.identity == "identity" {
            // Identity is missing - redirect to identity selection
            state.showIdentitySelection = true
        } else if state.action == "action" {
            // Identity is filled but action is missing - redirect to action selection
            state.showActionSelection = true
        } else {
            // Both are filled - proceed to confirmation
            state.showConfirmation = true
        }
    }
}

#Preview {
    VisionIdentityView()
}
