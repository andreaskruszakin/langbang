import SwiftUI

struct ActionSelectionView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var state: VisionCreationState
    @State private var customAction: String = ""
    @FocusState private var isTextFieldFocused: Bool
    @State private var keyboardHeight: CGFloat = 0
    
    // Sample action options
    private let actionOptions = [
        "workout",
        "go for a run",
        "prepare a healthy meal",
        "read a book",
        "Work on my business",
        "meditate for 5 mins",
        "take a cold plunge",
        "shoot content",
        "pray"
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
                        
                        // Main content - Natural flowing sentence layout for action selection
                        FlexibleSentenceView.actionSelection(
                            identity: state.identity,
                            onActionTap: { /* Not needed here since we're already in action selection */ }
                        )
                        .padding(.horizontal)
                        
                        // Divider
                        Rectangle()
                            .frame(height: 1)
                            .foregroundColor(.gray.opacity(0.3))
                            .padding(.horizontal)
                            .padding(.top, 40)
                        
                        // Selection text
                        Text("Select from below or type your own")
                            .foregroundColor(.gray)
                            .font(.system(size: 16, weight: .bold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal)
                            .padding(.vertical, 24)
                        
                        // Action options pills
                        VStack(spacing: 15) {
                            ForEach(actionOptions, id: \.self) { option in
                                Button(action: {
                                    state.action = option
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
                        TextField("action I take", text: $customAction)
                            .foregroundColor(.white)
                            .padding(.vertical, 16)
                            .padding(.leading)
                            .focused($isTextFieldFocused)
                        
                        Button(action: {
                            if !customAction.isEmpty {
                                state.action = customAction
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
            // Set initial value from state
            if state.action != "action" {
                customAction = state.action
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
    ActionSelectionView(state: VisionCreationState())
}
