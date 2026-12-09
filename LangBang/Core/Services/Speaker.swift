import AVFoundation

/// Says a line aloud with the system voice. The new-word card uses it for the meaning, in English,
/// right after the clip has said the word. Spoken words are content, so this is the one voice in the
/// app; `-muted` keeps it quiet for tests and recordings.
final class Speaker {
    static let shared = Speaker()
    private let synthesizer = AVSpeechSynthesizer()

    func say(_ text: String, language: String = "en-US") {
        synthesizer.stopSpeaking(at: .immediate)
        guard !LaunchOptions.current.muted else { return }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = 0.48
        synthesizer.speak(utterance)
    }

    func stop() { synthesizer.stopSpeaking(at: .immediate) }
}
