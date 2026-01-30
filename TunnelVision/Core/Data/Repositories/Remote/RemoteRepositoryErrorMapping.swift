import Foundation
import Supabase

extension Error {
    /// Maps low-level Supabase/Network errors to Domain-level ServiceError.
    var asServiceError: ServiceError {
        if let serviceError = self as? ServiceError {
            return serviceError
        }
        
        // Handle PostgrestError (Supabase database errors)
        // We use string representation check if we don't want to strictly bind to PostgrestError type
        // but since we are in the Data layer, we can import Postgrest.
        
        let errorString = "\(self)"
        
        if errorString.contains("JSON") || errorString.contains("decoding") {
            return .invalidPayload
        }
        
        if errorString.contains("404") || errorString.contains("not found") {
            return .notFound
        }
        
        if errorString.contains("409") || errorString.contains("duplicate") {
            return .conflict
        }
        
        if errorString.contains("401") || errorString.contains("JWT") || errorString.contains("expired") {
            return .notAuthenticated
        }
        
        return .backend(errorString)
    }
}
