import SwiftUI

struct EchoMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let isUser: Bool
    let timestamp: Date = Date()
}

struct EchoMirrorView: View {
    @State private var messages: [EchoMessage] = [
        EchoMessage(text: "Got it David.", isUser: false),
        EchoMessage(text: "When you say \"managing my time better,\" what’s the part that slips first?", isUser: false)
    ]
    @State private var inputText: String = ""
    @FocusState private var isInputFocused: Bool
    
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
                .offset(y: 240) // Positioned at the bottom
            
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
                            ForEach(messages) { message in
                                MessageBubble(message: message)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 100) // Space for input bar
                    }
                }
                .onChange(of: messages) { _ in
                    if let lastId = messages.last?.id {
                        withAnimation {
                            proxy.scrollTo(lastId, anchor: .bottom)
                        }
                    }
                }
                .onChange(of: isInputFocused) { focused in
                    if focused, let lastId = messages.last?.id {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            withAnimation {
                                proxy.scrollTo(lastId, anchor: .bottom)
                            }
                        }
                    }
                }
            }
            
            // Input Bar
            VStack {
                Spacer()
                ChatInputView(text: $inputText, isFocused: _isInputFocused, onSend: sendMessage)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear {
            // Add initial user message if needed or load history
        }
    }
    
    func sendMessage() {
        guard !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let newMessage = EchoMessage(text: inputText, isUser: true)
        withAnimation {
            messages.append(newMessage)
            inputText = ""
        }
        
        // Simulate response
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation {
                messages.append(EchoMessage(text: "That makes sense. Let's dig deeper.", isUser: false))
            }
        }
    }
}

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
                    .padding(.horizontal, 0) // Align left without bubble background for assistant if desired, or add style
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer()
            }
        }
    }
}

struct ChatInputView: View {
    @Binding var text: String
    @FocusState var isFocused: Bool
    var onSend: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Input Field Container
            HStack {
                TextField("Write what’s on your mind...", text: $text, axis: .vertical)
                    .lineLimit(1...4)
                    .focused($isFocused)
                    .foregroundColor(.white)
                    .submitLabel(.send)
                    .onSubmit(onSend)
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
                Image(systemName: "arrow.up")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(text.isEmpty ? .gray : .white)
                    .frame(width: 44, height: 44)
                    .background(
                        Group {
                            if #available(iOS 26.0, *) {
                                Circle()
                                    .fill(text.isEmpty ? Color.clear : Color.blue.opacity(0.8))
                                    .glassEffect()
                            } else {
                                Circle()
                                    .fill(text.isEmpty ? Color.gray.opacity(0.2) : Color.blue.opacity(0.8))
                            }
                        }
                    )
            }
            .disabled(text.isEmpty)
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

// Helper for rounded corners
extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape( RoundedCorner(radius: radius, corners: corners) )
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(roundedRect: rect, byRoundingCorners: corners, cornerRadii: CGSize(width: radius, height: radius))
        return Path(path.cgPath)
    }
}

struct EchoMirrorView_Previews: PreviewProvider {
    static var previews: some View {
        EchoMirrorView()
            .preferredColorScheme(.dark)
    }
}
