import AVFAudio
import Foundation

public final class SoundService: SoundServiceProtocol, @unchecked Sendable {
    // AVAudioPlayer isn't Sendable; we preload once and only trigger playback on main queue.
    private let players: [AppSound: AVAudioPlayer]
    private let preferences: SoundPreferencesProtocol

    public init(
        bundle: Bundle = .main,
        preferences: SoundPreferencesProtocol
    ) {
        Self.configureAudioSession()
        self.players = Self.loadPlayers(bundle: bundle)
        self.preferences = preferences
    }

    @MainActor
    public func play(_ sound: AppSound) {
        guard preferences.isSoundEffectsEnabled() else { return }
        guard let player = players[sound] else { return }

        if player.isPlaying {
            player.stop()
            player.currentTime = 0
        }

        player.play()
    }

    private static func loadPlayers(bundle: Bundle) -> [AppSound: AVAudioPlayer] {
        var result: [AppSound: AVAudioPlayer] = [:]
        registerFirstAvailable(
            sound: .habitCheckmarkTap,
            candidates: [
                (name: "habit_checkmark_tap", ext: "caf", subdirectory: "Sounds"),
                (name: "habit_checkmark_tap", ext: "caf", subdirectory: nil),
                (name: "Completed", ext: "mp3", subdirectory: "Sounds"),
                (name: "Completed", ext: "mp3", subdirectory: nil),
            ],
            bundle: bundle,
            into: &result
        )
        return result
    }

    private static func registerFirstAvailable(
        sound: AppSound,
        candidates: [(name: String, ext: String, subdirectory: String?)],
        bundle: Bundle,
        into players: inout [AppSound: AVAudioPlayer]
    ) {
        for candidate in candidates {
            let url: URL? = {
                if let subdirectory = candidate.subdirectory {
                    return bundle.url(forResource: candidate.name, withExtension: candidate.ext, subdirectory: subdirectory)
                }
                return bundle.url(forResource: candidate.name, withExtension: candidate.ext)
            }()
            guard let url else { continue }

            do {
                let player = try AVAudioPlayer(contentsOf: url)
                player.prepareToPlay()
                players[sound] = player
                return
            } catch {
                #if DEBUG
                print("❌ [SoundService] Failed to load \(candidate.name).\(candidate.ext): \(error)")
                #endif
            }
        }
        #if DEBUG
        let expected = candidates
            .map { candidate in
                if let subdirectory = candidate.subdirectory {
                    return "\(subdirectory)/\(candidate.name).\(candidate.ext)"
                }
                return "\(candidate.name).\(candidate.ext)"
            }
            .joined(separator: ", ")
        print("⚠️ [SoundService] Missing sound file. Tried: \(expected)")
        #endif
    }

    private static func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true, options: [])
        } catch {
            #if DEBUG
            print("⚠️ [SoundService] Failed to configure AVAudioSession: \(error)")
            #endif
        }
    }
}
