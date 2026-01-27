import Foundation
import os

/// Lightweight wrapper around os.Logger for structured logging.
public enum Log {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.davidpukha.TunnelVision"
    
    public static let habit = Logger(subsystem: subsystem, category: "Habit")
    public static let auth = Logger(subsystem: subsystem, category: "Auth")
    public static let database = Logger(subsystem: subsystem, category: "Database")
    public static let blocking = Logger(subsystem: subsystem, category: "Blocking")
    public static let general = Logger(subsystem: subsystem, category: "General")
}
