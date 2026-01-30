import Foundation

enum ServiceError: Error {
    case notAuthenticated
    case invalidPayload
    case backend(String)
    case conflict
    case encodingFailed
    case notFound
}
