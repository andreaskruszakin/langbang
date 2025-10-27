import SwiftUI

struct NameInputView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @State private var name: String = ""
    @State private var isCreatingProfile: Bool = false
    @State private var showError: Bool = false
    @State private var errorMessage: String = ""
    @FocusState private var isFocused: Bool
    
    var body: some View {
        ScrollView {
            VStack(spacing: 40.0) {
                Text("TUNNELVISION")
                    .font(.system(.title2, weight: .semibold))
                    .fixedSize()
                    .foregroundStyle(.primary)
                
                VStack(spacing: 16.0) {
                    Text("What’s your name?")
                        .font(.system(.title, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.primary)
                    Text("We’ll use this for your profile.")
                        .font(.system(.body))
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.white)
                }
                
                VStack(spacing: 16.0) {
                    VStack(spacing: 24.0) {
                        VStack(alignment: .leading, spacing: 12.0) {
                            TextField(
                                "Name",
                                text: $name,
                                prompt: Text("Your Name")
                                    .foregroundStyle(Color(red: 0.46382, green: 0.46429, blue: 0.47678))
                            )
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled(false)
                            .foregroundStyle(.white)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .frame(height: 53.0)
                            .clipShape(RoundedRectangle(cornerRadius: 16.0, style: .circular))
                            .overlay {
                                RoundedRectangle(cornerRadius: 16.0, style: .circular)
                                    .stroke(Color(red: 0.46382, green: 0.46429, blue: 0.47678))
                            }
                            .focused($isFocused)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity)
                    
                    if showError {
                        Text(errorMessage)
                            .font(.system(.footnote))
                            .foregroundStyle(.red)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16.0)
            .frame(maxWidth: .infinity, minHeight: 231.0, maxHeight: .infinity, alignment: .top)
        }
        .scrollDisabled(true)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .preferredColorScheme(.dark)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Button(action: { submitName() }) {
                    Text("Continue")
                        .font(.system(.body, weight: .medium))
                        .foregroundStyle(.black)
                        .padding(2.0)
                        .frame(maxWidth: .infinity)
                }
                .padding(12.0)
                .frame(maxWidth: .infinity)
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 64.0, style: .circular))
                .disabled(isCreatingProfile || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .background(.black)
        }
        .onAppear { isFocused = true }
    }
    
    private func submitName() {
        showError = false
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Please enter your name"
            showError = true
            return
        }
        authManager.progressToUsername(displayName: trimmed)
    }
}

#Preview {
    NameInputView()
        .environmentObject(AuthFlowManager.shared)
}