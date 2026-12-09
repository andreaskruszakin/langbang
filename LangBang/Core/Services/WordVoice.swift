import AVFoundation

/// Says a word in Japanese, then what it means in English, in Fumi's voice, the one Bang talks in.
/// The new-word card and the dictionary's hear button use it, so a learner hears the word and its
/// meaning together. The lines are ElevenLabs recordings made once by `scripts/content/voice_words.py`
/// and shipped in the bundle (`voice.json` maps each line to its file); the app never calls ElevenLabs.
/// A line with no recording falls back to the system voice. `-muted` keeps it quiet for tests and
/// recordings, and `-traceHaptics` writes each line's file to the trace UI tests read.
final class WordVoice {
    static let shared = WordVoice()

    /// The breath between the word and its meaning.
    private static let pause = 0.35

    private struct Manifest: Decodable {
        let ja: [String: String]
        let en: [String: String]
    }

    private let manifest: Manifest?
    private var player: AVAudioPlayer?
    private var saying: Task<Void, Never>?

    init(bundle: Bundle = .main) {
        manifest = bundle.url(forResource: "voice", withExtension: "json")
            .flatMap { try? JSONDecoder().decode(Manifest.self, from: Data(contentsOf: $0)) }
    }

    /// `japanese` in kana, as it is said: おいしい, not 美味しい.
    func say(_ japanese: String, meaning: String?) {
        stop()
        let english = meaning.flatMap { $0.isEmpty ? nil : $0 }
        let word = file(japanese, manifest?.ja)
        let gloss = english.flatMap { file($0, manifest?.en) }
        CardHapticTrace.shared.mark(word ?? "system-ja")
        if english != nil { CardHapticTrace.shared.mark(gloss ?? "system-en") }
        guard !LaunchOptions.current.muted else { return }

        guard let word else {
            Speaker.shared.say([(japanese, "ja-JP")] + (english.map { [($0, "en-US")] } ?? []))
            return
        }
        saying = Task {
            guard let length = play(word) else { return }
            try? await Task.sleep(for: .seconds(length + Self.pause))
            guard !Task.isCancelled, let english else { return }
            if let gloss { _ = play(gloss) } else { Speaker.shared.say([(english, "en-US")]) }
        }
    }

    func stop() {
        saying?.cancel()
        player?.stop()
        Speaker.shared.stop()
    }

    private func file(_ line: String, _ table: [String: String]?) -> String? {
        guard let name = table?[line], Bundle.main.url(forResource: name, withExtension: "m4a") != nil else { return nil }
        return name
    }

    /// Plays one recording and returns how long it is.
    private func play(_ name: String) -> TimeInterval? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        self.player = player
        player.play()
        return player.duration
    }
}
