public protocol SoundPreferencesProtocol: Sendable {
    func isSoundEffectsEnabled() -> Bool
    func setSoundEffectsEnabled(_ isEnabled: Bool)
}
