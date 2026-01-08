import Foundation

/// Response model from the Echo AI backend.
struct EchoChatResponse: Decodable {
    let response: String
    let userId: String
    let timestamp: String
    
    enum CodingKeys: String, CodingKey {
        case response
        case userId = "user_id"
        case timestamp
    }
}

/// Request model for the Echo AI backend.
private struct EchoChatRequest: Encodable {
    let message: String
    let userId: String
    
    enum CodingKeys: String, CodingKey {
        case message
        case userId = "user_id"
    }
}

/// Service for communicating with the Echo AI chat backend.
final class EchoChatService {
    static let shared = EchoChatService()
    
    private let baseURL = "http://127.0.0.1:8000/api/v1/chat"
    private let session: URLSession
    
    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        self.session = URLSession(configuration: config)
    }
    
    /// Sends a message to the Echo AI and returns the response.
    /// - Parameters:
    ///   - message: The user's message text
    ///   - userId: The user's unique identifier
    /// - Returns: The AI's response
    func sendMessage(_ message: String, userId: String) async throws -> EchoChatResponse {
        guard let url = URL(string: baseURL) else {
            throw EchoChatError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body = EchoChatRequest(message: message, userId: userId)
        request.httpBody = try JSONEncoder().encode(body)
        
        #if DEBUG
        print("🤖 [EchoChatService] Sending message to \(baseURL)")
        print("🤖 [EchoChatService] User ID: \(userId)")
        print("🤖 [EchoChatService] Message: \(message)")
        #endif
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw EchoChatError.invalidResponse
            }
            
            #if DEBUG
            print("🤖 [EchoChatService] Response status: \(httpResponse.statusCode)")
            if let responseString = String(data: data, encoding: .utf8) {
                print("🤖 [EchoChatService] Response body: \(responseString)")
            }
            #endif
            
            guard (200...299).contains(httpResponse.statusCode) else {
                throw EchoChatError.serverError(statusCode: httpResponse.statusCode)
            }
            
            let decoder = JSONDecoder()
            return try decoder.decode(EchoChatResponse.self, from: data)
        } catch let error as EchoChatError {
            throw error
        } catch {
            #if DEBUG
            print("❌ [EchoChatService] Network error: \(error.localizedDescription)")
            #endif
            throw EchoChatError.networkError(error)
        }
    }
}

/// Errors that can occur during Echo chat operations.
enum EchoChatError: LocalizedError {
    case invalidURL
    case invalidResponse
    case serverError(statusCode: Int)
    case networkError(Error)
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid server URL"
        case .invalidResponse:
            return "Invalid response from server"
        case .serverError(let code):
            return "Server error (code: \(code))"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        }
    }
}

