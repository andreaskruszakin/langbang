import SwiftUI

/// Main Echo chat interface for AI-powered reflection conversations.
struct EchoMirrorView: View {
    @State private var vm = EchoMirrorViewModel()
    @SwiftUI.FocusState private var isInputFocused: Bool
    
    var body: some View {
        ZStack {
            // Background
            Color(red: 0.07, green: 0.07, blue: 0.07).ignoresSafeArea()
            
            // Bottom Glow
            Rectangle()
                .foregroundColor(.clear)
                .frame(width: 400, height: 300)
                .background(
                    LinearGradient(
                        stops: [
                            Gradient.Stop(color: Color(red: 0.3, green: 0.35, blue: 0.4), location: 0.00),
                            Gradient.Stop(color: Color(red: 0.49, green: 0.64, blue: 0.83), location: 1.00),
                        ],
                        startPoint: UnitPoint(x: 0.5, y: 0),
                        endPoint: UnitPoint(x: 0.5, y: 1)
                    )
                )
                .cornerRadius(338)
                .blur(radius: 84)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .offset(y: 240)
            
            // Chat Content
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 20) {
                        // Header
                        Text("Echo")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 20)
                            .padding(.horizontal, 20)
                        
                        // Messages
                        LazyVStack(spacing: 16) {
                            ForEach(vm.messages) { message in
                                MessageBubble(message: message)
                            }
                            
                            // Loading indicator
                            if vm.isLoading {
                                TypingIndicator()
                                    .id("typing")
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 100)
                    }
                }
                .onChange(of: vm.messages) {
                    scrollToBottom(proxy: proxy)
                }
                .onChange(of: vm.isLoading) { oldValue, newValue in
                    if newValue {
                        scrollToBottom(proxy: proxy, anchor: "typing")
                    }
                }
                .onChange(of: isInputFocused) { oldValue, newValue in
                    if newValue {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            scrollToBottom(proxy: proxy)
                        }
                    }
                }
            }
            
            // Input Bar
            VStack {
                Spacer()
                ChatInputView(
                    text: $vm.inputText,
                    isFocused: _isInputFocused,
                    isLoading: vm.isLoading,
                    onSend: vm.sendMessage
                )
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
    
    private func scrollToBottom(proxy: ScrollViewProxy, anchor: String? = nil) {
        if let anchor {
            withAnimation(.easeOut(duration: 0.2)) {
                proxy.scrollTo(anchor, anchor: .bottom)
            }
        } else if let lastId = vm.messages.last?.id {
            withAnimation(.easeOut(duration: 0.2)) {
                proxy.scrollTo(lastId, anchor: .bottom)
            }
        }
    }
}

// MARK: - Message Bubble

struct MessageBubble: View {
    let message: EchoMessage
    
    var body: some View {
        HStack {
            if message.isUser {
                Spacer()
                Text(message.text)
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color(white: 0.2))
                    .cornerRadius(20, corners: [.topLeft, .topRight, .bottomLeft])
            } else {
                Text(message.text)
                    .foregroundColor(.white)
                    .padding(.horizontal, 0)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer()
            }
        }
    }
}

// MARK: - Typing Indicator

struct TypingIndicator: View {
    @State private var animating = false
    
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3) { index in
                Circle()
                    .fill(Color.white.opacity(0.5))
                    .frame(width: 8, height: 8)
                    .scaleEffect(animating ? 1.0 : 0.5)
                    .animation(
                        .easeInOut(duration: 0.6)
                        .repeatForever()
                        .delay(Double(index) * 0.2),
                        value: animating
                    )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { animating = true }
    }
}

// MARK: - Chat Input View

struct ChatInputView: View {
    @Binding var text: String
    @FocusState var isFocused: Bool
    var isLoading: Bool = false
    var onSend: () -> Void
    
    private var canSend: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isLoading
    }
    
    var body: some View {
        HStack(spacing: 12) {
            // Input Field Container
            HStack {
                TextField("Write what's on your mind...", text: $text, axis: .vertical)
                    .lineLimit(1...4)
                    .focused($isFocused)
                    .foregroundColor(.white)
                    .submitLabel(.send)
                    .onSubmit {
                        if canSend { onSend() }
                    }
                    .disabled(isLoading)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                Group {
                    if #available(iOS 26.0, *) {
                        RoundedRectangle(cornerRadius: 25)
                            .fill(.clear)
                            .glassEffect()
                    } else {
                        RoundedRectangle(cornerRadius: 25)
                            .fill(.ultraThinMaterial)
                    }
                }
            )
            
            // Send Button
            Button(action: onSend) {
                Group {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.white)
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(canSend ? .white : .gray)
                    }
                }
                .frame(width: 44, height: 44)
                .background(
                    Group {
                        if #available(iOS 26.0, *) {
                            Circle()
                                .fill(canSend ? Color.blue.opacity(0.8) : Color.clear)
                                .glassEffect()
                        } else {
                            Circle()
                                .fill(canSend ? Color.blue.opacity(0.8) : Color.gray.opacity(0.2))
                        }
                    }
                )
            }
            .disabled(!canSend)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
        .background(
            Color.black.opacity(isFocused ? 0.8 : 0.0)
                .ignoresSafeArea()
                .blur(radius: 20)
        )
    }
}

// MARK: - Helpers

extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

// MARK: - Preview

#Preview {
    EchoMirrorView()
        .preferredColorScheme(.dark)
}
