import Foundation

enum HabitsErrorMessage {
    static func load(_ error: Error) -> String? {
        message(for: error, defaultMessage: "Couldn’t load habits. Check your connection and try again.")
    }

    static func mutation(_ error: Error) -> String? {
        message(for: error, defaultMessage: "Something went wrong. Please try again.")
    }

    private static func message(for error: Error, defaultMessage: String) -> String? {
        if error is CancellationError {
            return nil
        }
        if error is URLError {
            return "Couldn’t load habits. Check your connection and try again."
        }
        return defaultMessage
    }
}
