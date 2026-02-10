import Foundation

public final class UserDefaultsSoundPreferences: SoundPreferencesProtocol, @unchecked Sendable {
    private enum Keys {
        static let soundEffectsEnabled = "settings.soundEffectsEnabled"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func isSoundEffectsEnabled() -> Bool {
        if defaults.object(forKey: Keys.soundEffectsEnabled) == nil {
            return true
        }
        return defaults.bool(forKey: Keys.soundEffectsEnabled)
    }

    public func setSoundEffectsEnabled(_ isEnabled: Bool) {
        defaults.set(isEnabled, forKey: Keys.soundEffectsEnabled)
    }
}
