import SwiftUI

struct NameInputView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @State private var name = ""
    @FocusState private var isNameFieldFocused: Bool
    @State private var showCursor = false
    @State private var isCreatingProfile = false
    @State private var showError = false
    @State private var errorMessage = ""
    
    // Reference to SupabaseManager
    @ObservedObject private var supabaseManager = SupabaseManager.shared
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // App title
                Text("TUNNELVISION")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                    .padding(.top, 50)
                
                Spacer().frame(height: 70)
                
                // Name question heading
                Text("What's your name?")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 60)
                
                // Name input field
                ZStack(alignment: .center) {
                    if name.isEmpty {
                        Text("Your name")
                            .font(.largeTitle.weight(.bold))
                            .multilineTextAlignment(.center)
                            .foregroundColor(Color(red: 0.34, green: 0.34, blue: 0.34))
                    }
                    
                    HStack(spacing: 0) {
                        Text(name)
                            .font(.largeTitle.weight(.bold))
                            .foregroundColor(.white)
                        
                        if isNameFieldFocused {
                            Rectangle()
                                .fill(Color.white)
                                .frame(width: 2, height: 42)
                                .opacity(showCursor ? 1 : 0)
                                .animation(Animation.easeInOut(duration: 0.6).repeatForever(), value: showCursor)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    
                    TextField("", text: $name)
                        .font(.largeTitle)
                        .foregroundColor(.clear)
                        .textInputAutocapitalization(.words)
                        .disableAutocorrection(false)
                        .focused($isNameFieldFocused)
                        .opacity(0)
                        .multilineTextAlignment(.center)
                }
                
                // Error message if any
                if showError {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .font(.system(size: 14))
                        .padding(.top, 16)
                }
                
                Spacer()
                
                // Continue button
                Button(action: {
                    hideKeyboard()
                    validateAndContinue()
                }) {
                    if isCreatingProfile {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .black))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.white)
                            .cornerRadius(16)
                    } else {
                    Text("Continue")
                        .font(.headline)
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(name.isEmpty ? Color.gray.opacity(0.3) : Color.white)
                        )
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 20)
                .disabled(name.isEmpty || isCreatingProfile)
            }
            .padding(.bottom, 20)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                isNameFieldFocused = true
                startCursorBlink()
            }
        }
        .onTapGesture {
            isNameFieldFocused = true
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    hideKeyboard()
                }
                .foregroundColor(.white)
            }
        }
    }
    
    private func validateAndContinue() {
        showError = false
        
        // Validate name if needed
        if name.isEmpty {
            showError = true
            errorMessage = "Please enter your name"
            return
        }
        
        // Proceed to username input using the AuthFlowManager
        authManager.progressToUsername(displayName: name)
    }
    
    private func startCursorBlink() {
        showCursor = true
    }
    
    private func hideKeyboard() {
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
}

#Preview {
    NameInputView()
    .environmentObject(AuthFlowManager.shared)
} 