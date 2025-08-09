import SwiftUI

struct IdentitySelectionView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var state: VisionCreationState
    @State private var customIdentity: String = ""
    @FocusState private var isTextFieldFocused: Bool
    @State private var keyboardHeight: CGFloat = 0
    
    // Sample identity options
    private let identityOptions = [
        "a disciplined person",
        "an active person",
        "a healthy person",
        "a focused person",
        "a confident person",
        "a creative person",
        "a mindful person",
        "a resilient person",
        "a productive person"
    ]
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header with title and close button - Fixed at top
                HStack {
                    Text("NEW VISION")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    Button(action: {
                        dismiss()
                    }) {
                        Image(systemName: "chevron.down")
                            .font(.title2)
                            .foregroundColor(.white)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 16)
                .padding(.bottom, 20)
                
                // Scrollable content - takes remaining space above text field
                ScrollView {
                    VStack(spacing: 0) {
                        Spacer()
                            .frame(height: 44) // Top spacing
                        
                        // Main content - Natural flowing sentence layout for identity selection
                        FlexibleSentenceView.identitySelection(
                            action: state.action,
                            onIdentityTap: { /* Not needed here since we're already in identity selection */ }
                        )
                        .padding(.horizontal)
                        
                        // Quote text
                        Text("\"The vision isn't to run a marathon, the vision is to be a runner.\"")
                            .font(.system(size: 20, weight: .medium, design: .default))
                            .italic()
                            .foregroundColor(.white)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 20)
                            .padding(.top, 32)
                            .padding(.bottom, 40)
                        
                        // Divider
                        Rectangle()
                            .frame(height: 1)
                            .foregroundColor(.gray.opacity(0.3))
                            .padding(.horizontal)
                        
                        // Selection text
                        Text("Select from below or type your own")
                            .foregroundColor(.gray)
                            .font(.system(size: 16, weight: .bold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal)
                            .padding(.vertical, 24)
                        
                        // Identity options pills
                        VStack(spacing: 15) {
                            ForEach(identityOptions, id: \.self) { option in
                                Button(action: {
                                    state.identity = option
                                    dismiss()
                                }) {
                                    Text(option)
                                        .foregroundColor(.white)
                                        .padding(.vertical, 12)
                                        .padding(.horizontal, 20)
                                        .background(
                                            Capsule()
                                                .fill(Color.gray.opacity(0.2))
                                        )
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(PlainButtonStyle())
                                .padding(.horizontal, 20)
                            }
                        }
                        .padding(.bottom, 40)
                    }
                }
                
                // Custom input field - Pinned to bottom/keyboard
                VStack(spacing: 0) {
                    Rectangle()
                        .frame(height: 1)
                        .foregroundColor(.gray.opacity(0.5))
                    
                    HStack {
                        TextField("type of person I want to be", text: $customIdentity)
                            .foregroundColor(.white)
                            .padding(.vertical, 16)
                            .padding(.leading)
                            .focused($isTextFieldFocused)
                        
                        Button(action: {
                            if !customIdentity.isEmpty {
                                state.identity = customIdentity
                                dismiss()
                            }
                        }) {
                            Image(systemName: "chevron.right")
                                .font(.title3)
                                .foregroundColor(.white)
                                .padding(.trailing)
                        }
                    }
                    .background(Color.black)
                }
                .background(Color.black)
                .padding(.bottom, keyboardHeight > 0 ? 0 : 34) // Safe area padding only when keyboard is hidden
            }
        }
        .onAppear {
            if state.identity != "identity" {
                customIdentity = state.identity
            }
            // Automatically focus the text field when view appears
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isTextFieldFocused = true
            }
            
            // Listen for keyboard notifications
            NotificationCenter.default.addObserver(
                forName: UIResponder.keyboardWillShowNotification,
                object: nil,
                queue: .main
            ) { notification in
                if let keyboardFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect {
                    keyboardHeight = keyboardFrame.height
                }
            }
            
            NotificationCenter.default.addObserver(
                forName: UIResponder.keyboardWillHideNotification,
                object: nil,
                queue: .main
            ) { _ in
                keyboardHeight = 0
            }
        }
        .onDisappear {
            // Clean up observers
            NotificationCenter.default.removeObserver(self)
        }
        .animation(.easeInOut(duration: 0.3), value: keyboardHeight)
    }
}

#Preview {
    IdentitySelectionView(state: VisionCreationState())
}
