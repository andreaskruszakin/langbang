import AVFoundation

/// Says lines aloud with the system voice, one after another. `WordVoice` falls back to it for a
/// word or meaning that has no recording. `-muted` keeps it quiet for tests and recordings.
final class Speaker {
    static let shared = Speaker()
    private let synthesizer = AVSpeechSynthesizer()

    /// Each line with its language, such as ("おいしい", "ja-JP") then ("tasty", "en-US").
    func say(_ lines: [(text: String, language: String)]) {
        synthesizer.stopSpeaking(at: .immediate)
        guard !LaunchOptions.current.muted else { return }
        for line in lines {
            let utterance = AVSpeechUtterance(string: line.text)
            utterance.voice = AVSpeechSynthesisVoice(language: line.language)
            utterance.rate = 0.48
            utterance.postUtteranceDelay = 0.3
            synthesizer.speak(utterance)
        }
    }

    func stop() { synthesizer.stopSpeaking(at: .immediate) }
}
