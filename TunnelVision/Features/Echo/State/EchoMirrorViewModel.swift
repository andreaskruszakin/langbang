import Foundation
import SwiftUI

/// Message model for Echo chat.
struct EchoMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let isUser: Bool
    let timestamp: Date
    
    init(text: String, isUser: Bool, timestamp: Date = Date()) {
        self.text = text
        self.isUser = isUser
        self.timestamp = timestamp
    }
}

/// ViewModel for EchoMirrorView managing chat state and AI communication.
@MainActor
final class EchoMirrorViewModel: ObservableObject {
    // MARK: - Published State
    
    @Published var messages: [EchoMessage] = []
    @Published var inputText: String = ""
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    // MARK: - Dependencies
    
    private let chatService: EchoChatService
    private let userId: String
    
    // MARK: - Init
    
    init(chatService: EchoChatService = .shared, userId: String? = nil) {
        self.chatService = chatService
        self.userId = userId ?? (SupabaseManager.shared.currentUser?.id.uuidString ?? UUID().uuidString)
        
        // Add initial greeting messages
        messages = [
            EchoMessage(text: "Hey there.", isUser: false),
            EchoMessage(text: "What's on your mind today?", isUser: false)
        ]
    }
    
    // MARK: - Actions
    
    /// Sends the current input text as a message.
    func sendMessage() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        
        // Append user message
        let userMessage = EchoMessage(text: trimmed, isUser: true)
        messages.append(userMessage)
        inputText = ""
        
        // Send to AI
        Task {
            await fetchAIResponse(for: trimmed)
        }
    }
    
    /// Fetches AI response for the given message.
    private func fetchAIResponse(for message: String) async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response = try await chatService.sendMessage(message, userId: userId)
            
            // Parse timestamp if provided, fallback to now
            let timestamp = parseTimestamp(response.timestamp) ?? Date()
            
            let aiMessage = EchoMessage(
                text: response.response,
                isUser: false,
                timestamp: timestamp
            )
            
            withAnimation(.easeInOut(duration: 0.2)) {
                messages.append(aiMessage)
            }
        } catch {
            #if DEBUG
            print("❌ [EchoMirrorViewModel] Error: \(error.localizedDescription)")
            #endif
            errorMessage = error.localizedDescription
            
            // Add fallback message on error
            let fallbackMessage = EchoMessage(
                text: "I'm having trouble connecting right now. Let's try again in a moment.",
                isUser: false
            )
            withAnimation {
                messages.append(fallbackMessage)
            }
        }
        
        isLoading = false
    }
    
    /// Parses ISO8601 timestamp string to Date.
    private func parseTimestamp(_ string: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: string) ?? ISO8601DateFormatter().date(from: string)
    }
    
    /// Clears all messages and resets to initial state.
    func reset() {
        messages = [
            EchoMessage(text: "Hey there.", isUser: false),
            EchoMessage(text: "What's on your mind today?", isUser: false)
        ]
        inputText = ""
        errorMessage = nil
    }
}
