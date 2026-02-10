public enum AppSound: Sendable, Hashable {
    case habitCheckmarkTap
}

public protocol SoundServiceProtocol: Sendable {
    @MainActor func play(_ sound: AppSound)
}
