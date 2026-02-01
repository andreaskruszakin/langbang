import Foundation
import os

public enum Logger {
    case ui
    case network
    case database
    case domain
    case system
    
    private var subsystem: String {
        Bundle.main.bundleIdentifier ?? "com.tunnelvision"
    }
    
    private var category: String {
        switch self {
        case .ui: return "UI"
        case .network: return "Network"
        case .database: return "Database"
        case .domain: return "Domain"
        case .system: return "System"
        }
    }
    
    private var logger: os.Logger {
        os.Logger(subsystem: subsystem, category: category)
    }
    
    public func debug(_ message: String) {
        logger.debug("\(message, privacy: .public)")
    }
    
    public func info(_ message: String) {
        logger.info("\(message, privacy: .public)")
    }
    
    public func error(_ message: String) {
        logger.error("\(message, privacy: .public)")
    }
    
    public func fault(_ message: String) {
        logger.fault("\(message, privacy: .public)")
    }
}
